import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mesh_call_service.dart';
import 'mesh_models.dart';
import 'mesh_transport.dart';
import '../pairing/identity.dart';
import '../safe_beacon/safety_status_service.dart';
import 'sos_payload.dart';
import 'sos_relay.dart';
import 'sos_relay_listener.dart';
import 'wifi_direct_transport.dart';

const _kServiceId = 'com.shongjog.mesh';

/// Prefix for media (image / video) filename hints sent alongside FILE payloads.
/// Format: `media:<payloadId>:<basename>:<type>` where type is `image` or `video`.
const _kMediaHintPrefix = 'media:';

/// Structured outcome of [MeshService.start].
///
/// `P2P_CLUSTER` is a Wi-Fi Direct / soft-AP strategy on Android — it does
/// NOT use the Bluetooth radio for transport (Bluetooth permissions are only
/// needed so the plugin can advertise/scan beacons). Turning Wi-Fi off
/// therefore prevents peer discovery. [ok] is true only if both advertising
/// and discovery started; [reason] is a short Bangla-safe tag the radar
/// screen can show in a snackbar.
class MeshStartResult {
  final bool ok;
  final bool advertisingOk;
  final bool discoveryOk;
  final bool wifiOn;
  final String? reason;

  const MeshStartResult({
    required this.ok,
    required this.advertisingOk,
    required this.discoveryOk,
    required this.wifiOn,
    this.reason,
  });

  static const success = MeshStartResult(
    ok: true,
    advertisingOk: true,
    discoveryOk: true,
    wifiOn: true,
  );

  static MeshStartResult fail(String reason, {required bool wifiOn}) =>
      MeshStartResult(
        ok: false,
        advertisingOk: false,
        discoveryOk: false,
        wifiOn: wifiOn,
        reason: reason,
      );
}



class MeshService {
  final Strategy strategy = Strategy.P2P_CLUSTER;
  String userName;

  /// Which transport backend is currently active. Null until [start] completes.
  MeshTransportType? activeTransport;

  /// GMS-free fallback transport. Lazily initialized only when GMS is absent.
  WifiDirectTransport? _wifiDirectTransport;
  StreamSubscription? _wdPeerSub;
  StreamSubscription? _wdMsgSub;

  final _peersController = StreamController<List<MeshPeer>>.broadcast();
  final _messagesController = StreamController<MeshMessage>.broadcast();
  final _connectionRequestsController = StreamController<ConnectionRequestEvent>.broadcast();

  final Map<String, MeshPeer> _peers = {};

  // Map to hold files that are currently downloading
  final Map<int, String> _incomingFiles = {};

  /// Timers for cleaning up disconnected peers after a TTL.
  final Map<String, Timer> _disconnectTimers = {};

  /// How long a disconnected peer stays in the list before removal.
  static const _disconnectTtl = Duration(seconds: 30);

  /// App-wide periodic timer that keeps discovery alive regardless of which
  /// screen is active. Previously this lived only in MeshRadarScreen and died
  /// when the user navigated away, breaking peer discovery for both devices.
  Timer? _discoveryTimer;
  static const _discoveryInterval = Duration(seconds: 15);

  /// Multi-hop SOS relay engine. Wired lazily — the listener is
  /// attached to the messages stream on first [start]().
  SosRelayEngine? _relayEngine;
  SosRelayListener? _relayListener;

  Stream<List<MeshPeer>> get peers => _peersController.stream;
  Stream<MeshMessage> get messages => _messagesController.stream;
  Stream<ConnectionRequestEvent> get connectionRequests => _connectionRequestsController.stream;

  List<MeshPeer> get peerList => _peers.values.toList();
  int get peerCount => _peers.length;

  MeshService._({required this.userName});

  bool _running = false;
  bool get isRunning => _running;

  /// Set by the first [start]; lets [resume] retry a start that failed
  /// without ever being the one to start mesh.
  bool _wanted = false;
  bool _paused = false;

  // 🔴 FIX 3: Added nearbyWifiDevices for Android 13+ P2P_CLUSTER
  static const _permissions = [
    Permission.bluetoothAdvertise,
    Permission.bluetoothConnect,
    Permission.bluetoothScan,
    Permission.location,
    Permission.nearbyWifiDevices,
  ];

  /// With [ask] false, only checks what is already granted.
  Future<bool> requestPermissions({bool ask = true}) async {
    final statuses = ask
        ? await _permissions.request()
        : {for (final p in _permissions) p: await p.status};

    return statuses[Permission.bluetoothAdvertise]!.isGranted &&
        statuses[Permission.bluetoothConnect]!.isGranted &&
        statuses[Permission.bluetoothScan]!.isGranted &&
        statuses[Permission.location]!.isGranted &&
        (statuses[Permission.nearbyWifiDevices] ?? PermissionStatus.granted)
            .isGranted;
    // nearbyWifiDevices may be null on older Androids where the permission
    // doesn't exist — treat missing as granted. On Android 13+ it IS
    // required for P2P_CLUSTER Wi-Fi Direct operations.
  }

  Future<MeshStartResult>? _starting;

  /// Start advertising and discovery. Concurrent calls share one attempt: the
  /// permission dialog itself pauses and resumes the app, so [resume] fires
  /// while the first start is still waiting on it.
  ///
  /// There is deliberately no connectivity pre-check. `connectivity_plus`
  /// reports whether there is a NETWORK, not whether the radio is on, so
  /// "none" is the normal state when the towers are down — exactly when mesh
  /// is needed. startAdvertising/startDiscovery are the only honest test.
  Future<MeshStartResult> start({bool askPermissions = true}) {
    _wanted = true;
    return _starting ??= _start(askPermissions).whenComplete(() {
      _starting = null;
    });
  }

  Future<MeshStartResult> _start(bool askPermissions) async {
    if (_running) return MeshStartResult.success;
    ensureRelayEngine();

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString('user_name') ?? '';
      if (savedName.isNotEmpty) {
        userName = '$kMeshPeerPrefix$savedName';
      }
    } catch (_) {}

    final granted = await requestPermissions(ask: askPermissions);
    if (!granted) {
      debugPrint('MeshService: permissions denied');
      return MeshStartResult.fail('permissions', wifiOn: true);
    }

    // ── Dual-Stack Transport Selection ───────────────────────────────────
    // Try Google Nearby first (fastest, peer-symmetric). If advertising
    // AND discovery both fail immediately, GMS is absent → fall back to
    // the GMS-free Wi-Fi Direct transport.
    bool advertisingOk = false;
    bool discoveryOk = false;

    try {
      advertisingOk = await Nearby().startAdvertising(
        userName,
        strategy,
        serviceId: _kServiceId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
    } catch (e) {
      debugPrint('MeshService: Nearby startAdvertising failed: $e');
    }

    try {
      discoveryOk = await Nearby().startDiscovery(
        userName,
        strategy,
        serviceId: _kServiceId,
        onEndpointFound: _onEndpointFound,
        onEndpointLost: _onEndpointLost,
      );
    } catch (e) {
      debugPrint('MeshService: Nearby startDiscovery failed: $e');
    }

    if (advertisingOk || discoveryOk) {
      // Nearby Connections is working → GMS is present.
      activeTransport = MeshTransportType.nearbyConnections;
      debugPrint('MeshService: using Nearby Connections (GMS detected)');
      _running = true;
      _startDiscoveryTimer();
      _peersController.add(peerList);
      return MeshStartResult(
        ok: true,
        advertisingOk: advertisingOk,
        discoveryOk: discoveryOk,
        wifiOn: true,
      );
    }

    // ── GMS absent: fall back to GMS-free Wi-Fi Direct ───────────────────
    debugPrint('MeshService: Nearby Connections unavailable → falling back to Wi-Fi Direct');
    final wdt = WifiDirectTransport();
    final wdOk = await wdt.start(userName);
    if (!wdOk) {
      return MeshStartResult.fail('radio_unavailable', wifiOn: true);
    }

    _wifiDirectTransport = wdt;
    activeTransport = MeshTransportType.wifiDirect;

    // Bridge WifiDirectTransport peers/messages into MeshService streams.
    _wdPeerSub = wdt.peers.listen((peers) {
      final gone = _peers.keys.toSet()..removeAll(peers.map((p) => p.id));
      gone.forEach(meshCallService.peerGone);
      _peers.clear();
      for (final p in peers) {
        _peers[p.id] = MeshPeer(
          endpointId: p.id,
          name: p.displayName,
          status: p.isConnected ? PeerStatus.connected : PeerStatus.disconnected,
        );
      }
      _peersController.add(peerList);
    });

    _wdMsgSub = wdt.messages.listen((msg) {
      // The id inside the message is the sender's own, not the plugin's
      // client id we address peers by, so match on name to get a sender we
      // can reply to.
      final peer =
          _peers.values.where((p) => p.name == msg.senderName).firstOrNull;
      _onBytes(
        peer?.endpointId ?? msg.senderId,
        _wifiDirectBytes(msg.text),
        senderName: msg.senderName,
      );
    });

    _running = true;
    _startDiscoveryTimer();
    _peersController.add(peerList);
    return MeshStartResult.success;
  }

  /// Undo [WifiDirectTransport.sendBytes]' base64 wrapping; anything else is
  /// plain text.
  static Uint8List _wifiDirectBytes(String text) {
    if (text.startsWith(WifiDirectTransport.bytesPrefix)) {
      try {
        return base64
            .decode(text.substring(WifiDirectTransport.bytesPrefix.length));
      } on FormatException {
        // A chat message that merely starts with the prefix.
      }
    }
    return utf8.encode(text);
  }

  /// App went to the background: stop scanning and the refresh timer to save
  /// battery. Advertising keeps running so other peers can still find us.
  void pause() {
    _paused = true;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    if (!_running || activeTransport == MeshTransportType.wifiDirect) return;
    Nearby().stopDiscovery().catchError(
        (e) => debugPrint('MeshService: pause stopDiscovery failed: $e'));
  }

  /// App came back to the foreground: retry a start that failed earlier (the
  /// user may have just turned a radio on), or resume the scan — but NOT
  /// underneath a live connection.
  ///
  /// `resumed` is not rare: it fires for a pulled-down notification shade, a
  /// dismissed permission dialog, the screen waking, or any app that briefly
  /// took focus. Restarting discovery AND advertising on every one of those
  /// tears down radio state that an established `P2P_CLUSTER` link is sitting
  /// on — so a mesh chat dropped every time a notification arrived.
  ///
  /// Advertising is deliberately not restarted here: [pause] never stopped
  /// it, so bouncing it is pure harm.
  void resume() {
    _paused = false;
    if (!_wanted) return;
    if (!_running) {
      // Never prompt from here: closing the permission dialog resumes the
      // app, which would prompt again.
      unawaited(start(askPermissions: false));
      return;
    }
    _startDiscoveryTimer();
    if (!hasLiveLink) unawaited(restartDiscovery());
  }

  /// True while any peer is connected or mid-reconnect — i.e. while the
  /// radio is carrying, or actively re-establishing, a real link.
  ///
  /// Every path that would restart discovery or advertising consults this
  /// first; see [_startDiscoveryTimer] for why bouncing the radio under a
  /// live link is what made mesh chat unstable.
  bool get hasLiveLink =>
      _peers.values.any((p) => p.status != PeerStatus.disconnected);

  /// Seed the peer map so [hasLiveLink] can be exercised without radios.
  @visibleForTesting
  void debugSeedPeers(List<MeshPeer> peers) {
    _peers
      ..clear()
      ..addEntries(peers.map((p) => MapEntry(p.endpointId, p)));
  }

  /// Start the app-wide discovery refresh timer. Idempotent — cancels any
  /// existing timer before creating a new one.
  ///
  /// **The refresh only runs while there is nothing to protect.** This timer
  /// exists to recover from a scan that has gone quiet without finding
  /// anyone; it used to fire unconditionally, so every 15 seconds — *even
  /// with peers connected* — it called `stopDiscovery()`/`startDiscovery()`
  /// and `stopAdvertising()`/`startAdvertising()`.
  ///
  /// On `P2P_CLUSTER` those are not passive scans: the strategy negotiates a
  /// Wi-Fi Direct / soft-AP group, and tearing advertising or discovery down
  /// disturbs that negotiation underneath a live connection. The result was a
  /// link that established fine and then destabilized on a 15-second
  /// cadence — dropped peers, stalled payloads, chat that "connects but
  /// isn't stable" — with the cause invisible because each individual
  /// restart is best-effort and swallows its own errors.
  ///
  /// Once a peer is connected the app no longer needs to hunt for it, so the
  /// refresh stands down and leaves the radio alone. Discovery and
  /// advertising both remain *running* from [start] — this only stops the
  /// periodic bounce. When the last peer drops, [hasLiveLink] goes false and
  /// the refresh resumes on the next tick.
  void _startDiscoveryTimer() {
    _discoveryTimer?.cancel();
    if (_paused) return; // resume() starts it
    _discoveryTimer = Timer.periodic(_discoveryInterval, (_) {
      if (!_running) return;
      if (hasLiveLink) return;
      restartDiscovery();
      restartAdvertising();
    });
  }

  Future<void> restartDiscovery() async {
    if (!_running) return;
    if (activeTransport == MeshTransportType.wifiDirect) {
      await _wifiDirectTransport?.restartDiscovery();
      return;
    }
    try {
      await Nearby().stopDiscovery();
      await Nearby().startDiscovery(
        userName,
        strategy,
        serviceId: _kServiceId,
        onEndpointFound: _onEndpointFound,
        onEndpointLost: _onEndpointLost,
      );
    } catch (_) {
      // Discovery start is best-effort; a failure here just means no peers
      // are found until the next start attempt.
    }
  }

  /// Restart advertising so the username is always broadcast to nearby peers.
  /// If advertising was dropped by the OS, this re-establishes it.
  Future<void> restartAdvertising() async {
    if (!_running) return;
    if (activeTransport == MeshTransportType.wifiDirect) return;
    try {
      await Nearby().stopAdvertising();
      await Nearby().startAdvertising(
        userName,
        strategy,
        serviceId: _kServiceId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
    } catch (_) {
      // Advertising restart is best-effort.
    }
  }

  Future<void> stop() async {
    _running = false;
    _wanted = false;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _wdPeerSub?.cancel();
    _wdMsgSub?.cancel();
    if (activeTransport == MeshTransportType.wifiDirect) {
      await _wifiDirectTransport?.stop();
    } else {
      await Nearby().stopAdvertising();
      await Nearby().stopDiscovery();
      await Nearby().stopAllEndpoints();
    }
    for (final t in _disconnectTimers.values) {
      t.cancel();
    }
    _disconnectTimers.clear();
    _peers.clear();
    _incomingFiles.clear();
    _peersController.add(peerList);
  }

  void dispose() {
    _peersController.close();
    _messagesController.close();
  }

  void _onEndpointFound(String id, String name, String serviceId) {
    if (!name.startsWith(kMeshPeerPrefix)) return;

    final existing = _peers[id];
    if (existing != null && existing.status == PeerStatus.connected) return;

    final displayName = name.substring(kMeshPeerPrefix.length);
    if (displayName.isEmpty) return;

    // Deduplication by display name: if a different endpoint ID arrives with
    // the same name (e.g. the peer restarted and got a new ID), remove the
    // stale entry so the user doesn't see two entries for the same person.
    String? staleId;
    for (final entry in _peers.entries) {
      if (entry.key != id && entry.value.name == name) {
        staleId = entry.key;
        break;
      }
    }
    if (staleId != null) {
      _disconnectTimers.remove(staleId)?.cancel();
      _peers.remove(staleId);
    }

    // If this peer was disconnected, cancel its cleanup timer — it's
    // coming back into range. The connection flow will promote it to
    // connected via _onConnectionResult.
    _disconnectTimers.remove(id)?.cancel();

    _peers[id] = MeshPeer(
      endpointId: id,
      name: name,
      status: PeerStatus.disconnected,
    );
    _peersController.add(peerList);

    // Auto-reconnect if this peer was previously connected or reconnecting
    // (i.e. we had an active session that dropped). This avoids requiring
    // the user to manually tap to reconnect every time discovery finds the
    // peer again.
    if (existing != null &&
        (existing.status == PeerStatus.reconnecting ||
         existing.status == PeerStatus.connected)) {
      connectToEndpoint(id);
    }
  }

  /// Initiate a connection to a discovered peer.
  /// Called when the user taps on a peer in the radar list.
  Future<bool> connectToEndpoint(String endpointId) async {
    try {
      await Nearby().requestConnection(
        userName,
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
      return true;
    } catch (e) {
      debugPrint('MeshService: connectToEndpoint failed: $e');
      return false;
    }
  }

  void _onEndpointLost(String? id) {
    if (id == null) return;
    final peer = _peers[id];
    if (peer == null) return;
    _peers[id] = peer.copyWith(status: PeerStatus.reconnecting);
    _peersController.add(peerList);

    // Start a TTL timer for cleanup if the endpoint doesn't return.
    _disconnectTimers[id]?.cancel();
    _disconnectTimers[id] = Timer(_disconnectTtl, () {
      final p = _peers.remove(id);
      _disconnectTimers.remove(id);
      if (p != null) _peersController.add(peerList);
    });
  }

  void _onConnectionInitiated(String id, ConnectionInfo info) {
    if (info.isIncomingConnection) {
      _connectionRequestsController.add(ConnectionRequestEvent(id, info.endpointName));
    } else {
      acceptConnection(id);
    }
  }

  void acceptConnection(String id) {
    Nearby().acceptConnection(
      id,
      onPayLoadRecieved: _onPayloadReceived,
      onPayloadTransferUpdate: _onPayloadTransferUpdate,
    );
  }

  void rejectConnection(String id) {
    Nearby().rejectConnection(id);
  }

  void _onConnectionResult(String id, Status status) {
    if (status == Status.CONNECTED) {
      _disconnectTimers.remove(id)?.cancel();
      final existing = _peers[id];
      _peers[id] = MeshPeer(
        endpointId: id,
        name: existing?.name ?? id,
        status: PeerStatus.connected,
      );
      _peersController.add(peerList);
    } else {
      _peers.remove(id);
      _disconnectTimers.remove(id)?.cancel();
      _peersController.add(peerList);
    }
  }

  void _onDisconnected(String id) {
    meshCallService.peerGone(id);
    final peer = _peers[id];
    if (peer == null) return;
    // Mark as reconnecting — Nearby may auto-reconnect if the peer
    // comes back into range via onEndpointFound.
    _peers[id] = peer.copyWith(status: PeerStatus.reconnecting);
    _peersController.add(peerList);

    // Start a TTL timer: if the peer doesn't reconnect within
    // [_disconnectTtl], remove it from the map entirely.
    _disconnectTimers[id]?.cancel();
    _disconnectTimers[id] = Timer(_disconnectTtl, () {
      final p = _peers.remove(id);
      _disconnectTimers.remove(id);
      if (p != null) _peersController.add(peerList);
    });
  }

  /// Map of payloadId → basename, populated when the paired bytes hint
  /// arrives before (or after) the FILE payload's SUCCESS callback. The
  /// receiver renames the materialized file with this basename so the
  /// extension matches what the sender recorded.
  final Map<int, String> _incomingFilenames = {};

  /// File extensions a peer is allowed to induce, per message type.
  ///
  /// The extension is the ONLY thing taken from a peer-supplied filename
  /// hint — see [safeExtensionFor] for why the name itself is discarded.
  static const _allowedExtensions = <MessageType, Set<String>>{
    MessageType.voice: {'m4a', 'aac', 'wav', 'mp3', 'ogg', 'opus', '3gp'},
    MessageType.image: {'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'},
    MessageType.video: {'mp4', 'mov', '3gp', 'mkv', 'webm'},
  };

  static const _defaultExtensions = <MessageType, String>{
    MessageType.voice: 'm4a',
    MessageType.image: 'jpg',
    MessageType.video: 'mp4',
  };

  /// Pull a safe file extension out of a peer-supplied filename hint.
  ///
  /// **Why the peer's filename is never used as a filename.** The hint
  /// arrives inside a bytes payload from another device
  /// (`voice:<id>:<basename>`), so every byte of it is attacker-controlled.
  /// It used to be concatenated straight onto the app documents directory:
  ///
  /// ```dart
  /// final dest = '${dir.path}/$basename';   // basename came from the peer
  /// ```
  ///
  /// That is the same directory [ModelManager] keeps its weights in, as
  /// `model_<variant>.litertlm` — a name any reader of this repo knows. So a
  /// connected peer could send a one-byte file hinted
  /// `voice:1:model_e2b.litertlm` and destroy the 2.5 GB on-device model,
  /// silently killing offline AI, which is the whole premise of this app. A
  /// `../` in the hint escaped upward into `shared_prefs/` and `databases/`
  /// as well.
  ///
  /// The hint's only legitimate purpose was ever to carry the extension, so
  /// that is all we read from it — the receiver names the file itself. An
  /// unrecognised or absent extension falls back to the default for [type]
  /// rather than being honoured, so no peer input reaches the path at all.
  @visibleForTesting
  static String safeExtensionFor(String hint, MessageType type) {
    final fallback = _defaultExtensions[type] ?? 'bin';
    final allowed = _allowedExtensions[type];
    if (allowed == null) return fallback;

    // Take the text after the final dot of the final path segment, so
    // `../../x.tar.gz` yields `gz` and `..` yields nothing.
    final lastSegment = hint.split(RegExp(r'[/\\]')).last;
    final dot = lastSegment.lastIndexOf('.');
    if (dot < 0 || dot == lastSegment.length - 1) return fallback;

    final ext = lastSegment.substring(dot + 1).toLowerCase();
    return allowed.contains(ext) ? ext : fallback;
  }

  void _onPayloadReceived(String endpointId, Payload payload) {
    if (payload.type == PayloadType.BYTES) {
      final bytes = payload.bytes;
      if (bytes == null) return;
      _onBytes(endpointId, bytes);
    } else if (payload.type == PayloadType.FILE) {
      // 🔴 FIX 1: Store the file URI, but DO NOT send to UI yet.
      if (payload.uri != null) {
        _incomingFiles[payload.id] = payload.uri!;
      }
    }
  }

  /// Feed [text] in as if [endpointId] had sent it, without a radio.
  @visibleForTesting
  void debugReceive(String endpointId, String text) =>
      _onBytes(endpointId, utf8.encode(text));

  /// Handle one incoming bytes payload, whichever transport carried it.
  void _onBytes(String endpointId, Uint8List bytes, {String? senderName}) {
    final callPrefix = utf8.encode('CALL_AUDIO:');
    if (bytes.length >= callPrefix.length) {
      bool match = true;
      for (int i = 0; i < callPrefix.length; i++) {
        if (bytes[i] != callPrefix[i]) {
          match = false;
          break;
        }
      }
      if (match) {
        final audioData = bytes.sublist(callPrefix.length);
        meshCallService.feedIncomingAudio(audioData, endpointId);
        return;
      }
    }

    final text = utf8.decode(bytes, allowMalformed: true);
    // Voice filename hint: "voice:<payloadId>:<basename>". Cache the
    // basename for the FILE payload's SUCCESS handler. Non-voice chat
    // bytes that happen to start with "voice:" are ignored safely.
    if (text.startsWith('voice:')) {
      final parts = text.split(':');
      if (parts.length >= 3) {
        final id = int.tryParse(parts[1]);
        if (id != null) _incomingFilenames[id] = parts[2];
      }
      return;
    }
    // Media (image/video) filename hint: "media:<payloadId>:<basename>:<type>"
    if (text.startsWith(_kMediaHintPrefix)) {
      final parts = text.split(':');
      if (parts.length >= 4) {
        final id = int.tryParse(parts[1]);
        if (id != null) {
          // Store basename + type separated by '|'
          _incomingFilenames[id] = '${parts[2]}|${parts[3]}';
        }
      }
      return;
    }
    if (text.startsWith('CALL_SIG:')) {
      meshCallService.handleRawSignal(
        text.substring('CALL_SIG:'.length),
        endpointId,
      );
      return;
    }
    // Safety-status intercept: feed into SafetyStatusService so the
    // admin dashboard sees live safe/danger counts. Does NOT
    // suppress the chat bubble — the user still sees the report as
    // a text message in mesh chat.
    if (SosPayload.isReport(text)) {
      final jsonPart = text.substring(text.indexOf(':') + 1);
      unawaited(safetyStatusService.ingestJson(jsonPart));
    }
    final peerName =
        _peers[endpointId]?.name ?? senderName ?? endpointId;
    final msg = MeshMessage(
      senderId: endpointId,
      senderName: peerName,
      text: text,
      type: MessageType.text,
    );
    // Run through the relay engine if wired. The listener handles
    // emission back to the controller so we don't double-emit.
    final listener = _relayListener;
    if (listener != null) {
      listener.onIncoming(msg, rawBytes: bytes);
    } else {
      _messagesController.add(msg);
    }
  }

  /// SharedPreferences key for "copy media a peer sends me into my gallery".
  /// Default OFF — see the call site in [_materializeFile].
  static const prefAutoSaveMeshMedia = 'pref_mesh_autosave_media';

  Future<bool> _autoSaveMediaEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefAutoSaveMeshMedia) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Materialize a received FILE payload from a `content://` URI into real
  /// storage — always the app-private documents dir, under a name this
  /// device chooses. Images/videos are additionally copied to the gallery
  /// only when the user has opted in.
  Future<_MaterializedFile?> _materializeFile(
      int payloadId, String sourceUri) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final hint = _incomingFilenames.remove(payloadId) ?? '';

      // hint format: "basename" (voice) or "basename|type" (media)
      String rawName;
      MessageType msgType;
      if (hint.contains('|')) {
        final parts = hint.split('|');
        rawName = parts[0];
        msgType = parts[1] == 'video' ? MessageType.video : MessageType.image;
      } else {
        rawName = hint;
        msgType = MessageType.voice;
      }

      // The receiver names the file; only the extension is taken from the
      // peer, and only from an allowlist. See [safeExtensionFor] — the peer's
      // own basename used to land in this path verbatim, which let a
      // connected device overwrite the on-device model weights.
      final ext = safeExtensionFor(rawName, msgType);
      final dest = '${dir.path}/mesh_${msgType.name}_$payloadId.$ext';
      await Nearby().copyFileAndDeleteOriginal(sourceUri, dest);

      // Copy images/videos into the device gallery — but only with standing
      // consent. This writes a file a stranger in mesh range chose, under a
      // name they influenced, into the user's camera roll; doing that
      // unconditionally made every accepted peer able to drop media onto the
      // device. Opt-in, default off (see SettingsScreen → mesh media).
      if (msgType == MessageType.image || msgType == MessageType.video) {
        if (await _autoSaveMediaEnabled()) {
          try {
            if (msgType == MessageType.image) {
              await Gal.putImage(dest);
            } else {
              await Gal.putVideo(dest);
            }
          } catch (e) {
            debugPrint('MeshService: gallery save failed (non-fatal): $e');
          }
        }
      }

      return _MaterializedFile(dest, msgType);
    } catch (e) {
      debugPrint('MeshService: failed to materialize file: $e');
      _incomingFilenames.remove(payloadId);
      return null;
    }
  }

  // 🔴 FIX 1: Only pass the file to the UI when download completes
  void _onPayloadTransferUpdate(String endpointId, PayloadTransferUpdate update) {
    if (update.status == PayloadStatus.SUCCESS) {
      final sourceUri = _incomingFiles.remove(update.id);
      if (sourceUri == null) return;
      // Copy the content:// URI into real storage asynchronously; emit the
      // message once the copy completes. If the copy fails we surface a
      // text-fallback so the chat bubble is never a silent dead tap.
      _materializeFile(update.id, sourceUri).then((result) {
        if (result == null) return;
        final peerName = _peers[endpointId]?.name ?? endpointId;
        _messagesController.add(MeshMessage(
          senderId: endpointId,
          senderName: peerName,
          text: '',
          type: result.type,
          filePath: result.path,
        ));
      });
    } else if (update.status == PayloadStatus.FAILURE || update.status == PayloadStatus.CANCELED) {
      _incomingFiles.remove(update.id);
      _incomingFilenames.remove(update.id);
    }
  }

  /// Connected peers, or just [targetEndpointId] if it is connected.
  List<MeshPeer> _connectedPeers(String? targetEndpointId) => [
        for (final p in _peers.values)
          if (p.status == PeerStatus.connected &&
              (targetEndpointId == null || p.endpointId == targetEndpointId))
            p,
      ];

  /// Send [text] over the active transport. True once at least one peer's
  /// transport has accepted it — accepted, not acknowledged: neither
  /// transport reports that the other phone received it.
  Future<bool> _sendText(String text, {String? targetEndpointId}) async {
    final bytes = utf8.encode(text);
    final sent = await Future.wait(
        _connectedPeers(targetEndpointId).map((peer) async {
      try {
        if (activeTransport == MeshTransportType.wifiDirect) {
          return await _wifiDirectTransport?.sendTextToPeer(
                  peer.endpointId, text) ??
              false;
        }
        await Nearby().sendBytesPayload(peer.endpointId, bytes);
        return true;
      } catch (e) {
        debugPrint('MeshService: send failed to ${peer.name}: $e');
        return false;
      }
    }));
    return sent.contains(true);
  }

  /// Send a file, then the bytes hint that tells the receiver what it is.
  /// True once at least one peer's transport has accepted the file.
  Future<bool> _sendFile(
    String path,
    String Function(int payloadId) hint, {
    String? targetEndpointId,
  }) async {
    // ponytail: no files over Wi-Fi Direct — our transport never downloads
    // what it is offered, so a "sent" file would reach nobody. Wire
    // streamReceivedFilesInfo/downloadFile to lift this.
    if (activeTransport == MeshTransportType.wifiDirect) return false;
    final sent = await Future.wait(
        _connectedPeers(targetEndpointId).map((peer) async {
      try {
        final id = await Nearby().sendFilePayload(peer.endpointId, path);
        await Nearby()
            .sendBytesPayload(peer.endpointId, utf8.encode(hint(id)));
        return true;
      } catch (e) {
        debugPrint('MeshService: file send failed to ${peer.name}: $e');
        return false;
      }
    }));
    return sent.contains(true);
  }

  /// Returns true if the message was handed to at least one peer.
  ///
  /// `SAFE:`/`DANGER:` reports sent through here are relayed onward by every
  /// phone that receives them (see [SosRelayListener]). This phone's own
  /// report is signed here, so no sender can forget to.
  Future<bool> sendMessage(String text,
      {String? targetEndpointId, bool echoSelf = true}) async {
    if (SosPayload.isReport(text)) {
      if (_connectedPeers(targetEndpointId).isEmpty) return false;
      if (_isMyReport(text)) text = await signReport(text);
      ensureRelayEngine().markOwn(text);
    }
    final delivered =
        await _sendText(text, targetEndpointId: targetEndpointId);
    // H7 FIX: only add to chat when at least one peer confirmed delivery.
    // Previously the self-bubble was unconditional so the user saw "sent"
    // even when no peers were connected.
    // H8 FIX: use the user's own display name (stripped prefix) instead of
    // the hardcoded English literal 'Me', which violated the Bangla-only UI.
    if (delivered && echoSelf) {
      final selfName = userName.startsWith(kMeshPeerPrefix)
          ? userName.substring(kMeshPeerPrefix.length)
          : userName;
      _messagesController.add(MeshMessage(
        senderId: kMeshSelfId,
        senderName: selfName,
        text: text,
        type: MessageType.text,
        recipientId: targetEndpointId,
      ));
    }
    return delivered;
  }

  /// Not text somebody pasted into a chat: our signature under another
  /// person's words would make them ours.
  static bool _isMyReport(String text) {
    try {
      final mine = safetyStatusService.myReport;
      final json = jsonDecode(text.substring(text.indexOf(':') + 1));
      return mine != null &&
          reportContent(json as Map<String, dynamic>) ==
              reportContent(mine.toJson());
    } catch (_) {
      return false; // Hand-typed "SAFE: ..." chat text.
    }
  }

  /// Lazily wire the SOS relay engine. Idempotent — call from app
  /// startup. Returns the same listener on subsequent calls.
  SosRelayListener ensureRelayEngine() {
    // A random id, not the user's name: two people with the same name would
    // each refuse to relay what the other had already passed on.
    final engine = _relayEngine ??= SosRelayEngine(
      localDevice: Random.secure().nextInt(1 << 32).toRadixString(16),
    );
    return _relayListener ??= SosRelayListener(
      engine: engine,
      sendToAll: (bytes) => _sendText(utf8.decode(bytes)),
      emit: _messagesController.add,
    );
  }

  /// Send raw bytes to a specific peer, using the active transport.
  /// H5 FIX: used by MeshCallService for audio chunks so that
  /// GMS-free (WifiDirect) devices don't crash on Nearby().
  Future<void> sendBytesToPeer(String endpointId, Uint8List bytes) async {
    try {
      if (activeTransport == MeshTransportType.wifiDirect) {
        await _wifiDirectTransport?.sendBytes(endpointId, bytes);
      } else {
        await Nearby().sendBytesPayload(endpointId, bytes);
      }
    } catch (e) {
      debugPrint('MeshService: sendBytesToPeer failed to $endpointId: $e');
    }
  }

  /// Send a voice file to connected peers.
  ///
  /// When [targetEndpointId] is null the file is broadcast to every connected
  /// peer; when set, only that peer receives it (used by the per-peer chat).
  ///
  /// The `nearby_connections` plugin stores FILE payloads under
  /// `Downloads/.nearby/` with a generic, extension-less name, so we also
  /// send a paired bytes hint `voice:<payloadId>:<basename>` that the
  /// receiver uses to rename the copied file. `payloadId` is the id that
  /// nearby_connections auto-assigns and returns from `sendFilePayload`,
  /// forwarded into the hint so the receiver's `onPayloadTransferUpdate`
  /// can correlate.
  ///
  /// Returns the persisted file path used for the local chat bubble, or
  /// null if no peers are connected.
  Future<String?> sendVoiceMessage(String filePath,
      {String? targetEndpointId}) async {
    if (_connectedPeers(targetEndpointId).isEmpty) return null;
    final basename = filePath.split('/').last;

    // Persist the recording into app-private storage so it survives the
    // temp-directory cleanup and the sender can replay their own voice.
    String? localPath;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final dest = '${dir.path}/$basename';
      final src = File(filePath);
      if (await src.exists()) {
        await src.copy(dest);
        localPath = dest;
      }
    } catch (e) {
      debugPrint('MeshService: failed to persist sender voice: $e');
      localPath = filePath; // Fallback to temp path
    }

    final sendPath = localPath ?? filePath;
    final delivered = await _sendFile(
      sendPath,
      (id) => 'voice:$id:$basename',
      targetEndpointId: targetEndpointId,
    );
    // Same contract as sendMessage's H7 FIX: only show the "sent" bubble when
    // a payload actually went to a connected peer. Every peer can be
    // reconnecting at send time, which is a normal mesh-radio state — echoing
    // unconditionally told the user their voice note had been delivered when
    // it never left the device.
    if (!delivered) return null;
    final selfName = userName.startsWith(kMeshPeerPrefix)
        ? userName.substring(kMeshPeerPrefix.length)
        : userName;
    _messagesController.add(MeshMessage(
      senderId: kMeshSelfId,
      senderName: selfName,
      text: '',
      type: MessageType.voice,
      filePath: sendPath,
      recipientId: targetEndpointId,
    ));
    // Clean up the temp recording after a short delay. The persisted copy
    // in app-private storage is what the sender's bubble points to.
    Timer(const Duration(seconds: 10), () {
      final f = File(filePath);
      if (f.existsSync()) {
        f.delete().catchError((_) => f);
      }
    });
    return sendPath;
  }
  /// Send an image or video file to a peer over the mesh.
  ///
  /// Mirrors [sendVoiceMessage]: sends a FILE payload + a bytes hint
  /// so the receiver can name it correctly and knows whether to treat
  /// it as [MessageType.image] or [MessageType.video].
  /// The received file is automatically saved to the device gallery.
  Future<String?> sendMediaMessage(
    String filePath, {
    required MessageType type,
    String? targetEndpointId,
  }) async {
    assert(type == MessageType.image || type == MessageType.video);
    if (_connectedPeers(targetEndpointId).isEmpty) return null;
    final basename = filePath.split('/').last;
    final typeTag = type == MessageType.video ? 'video' : 'image';

    // Persist into app-private storage so the sender's bubble can display it.
    String? localPath;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final dest = '${dir.path}/$basename';
      final src = File(filePath);
      if (await src.exists()) {
        await src.copy(dest);
        localPath = dest;
      }
    } catch (e) {
      debugPrint('MeshService: failed to persist sender media: $e');
      localPath = filePath;
    }

    final sendPath = localPath ?? filePath;
    final delivered = await _sendFile(
      sendPath,
      (id) => '$_kMediaHintPrefix$id:$basename:$typeTag',
      targetEndpointId: targetEndpointId,
    );

    // As in sendMessage/sendVoiceMessage: no "sent" bubble unless a payload
    // actually reached a connected peer.
    if (!delivered) return null;
    final selfName = userName.startsWith(kMeshPeerPrefix)
        ? userName.substring(kMeshPeerPrefix.length)
        : userName;
    _messagesController.add(MeshMessage(
      senderId: kMeshSelfId,
      senderName: selfName,
      text: '',
      type: type,
      recipientId: targetEndpointId,
      filePath: sendPath,
    ));
    return sendPath;
  }
}

/// Result of materializing a received FILE payload.
class _MaterializedFile {
  final String path;
  final MessageType type;
  const _MaterializedFile(this.path, this.type);
}

final meshService = MeshService._(
  userName: '$kMeshPeerPrefix${Random.secure().nextInt(0x1000000).toRadixString(16).padLeft(6, '0')}',
);