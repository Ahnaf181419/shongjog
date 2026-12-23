import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';

import 'mesh_models.dart';
import 'mesh_service.dart';

/// Wire-level call signalling message types.
/// Sent as JSON bytes over the mesh payload channel.
enum CallSignal { invite, accept, reject, hangup }

/// A single signalling envelope sent between peers.
class CallSignalMessage {
  final CallSignal signal;
  final String fromId;
  final String fromName;

  CallSignalMessage({
    required this.signal,
    required this.fromId,
    required this.fromName,
  });

  Map<String, dynamic> toJson() => {
        '_call': true,
        'sig': signal.name,
        'fromId': fromId,
        'fromName': fromName,
      };

  static CallSignalMessage? tryParse(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      if (m['_call'] != true) return null;
      return CallSignalMessage(
        signal: CallSignal.values.byName(m['sig'] as String),
        fromId: m['fromId'] as String,
        fromName: m['fromName'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

/// State machine for an active call.
enum CallState { idle, ringing, active, ended }

/// Full-duplex offline voice call over Nearby Connections.
///
/// Architecture:
///   MIC → record package startStream (PCM 8kHz mono 16-bit) → Uint8List chunks
///        → Nearby().sendBytesPayload(peer) (via a special payload prefix)
///
///   Nearby bytes payload → strip prefix → MethodChannel → Android AudioTrack
///        → speaker (earpiece or loudspeaker)
///
/// The 8kHz/16-bit mono rate (~16 KB/s) is intentionally conservative to
/// fit within BLE/Wi-Fi Direct bandwidth budgets for disaster zones.
/// Quality is equivalent to a standard voice call (G.711 µ-law).
class MeshCallService {
  static const _audioPrefix = 'CALL_AUDIO:';
  static const _signalPrefix = 'CALL_SIG:';
  static const _audioChannel = MethodChannel('dev.hackathon.shongjog/audio_track');

  final AudioRecorder _recorder = AudioRecorder();

  String? _remotePeerId;
  String? _remoteName;
  CallState _state = CallState.idle;
  bool _muted = false;
  bool _speakerOn = true;
  bool _audioStarted = false;

  /// True only while WE placed the current call. A peer's `accept` opens our
  /// microphone, so it is honoured only for a call we started — otherwise a
  /// peer could send `invite` then `accept` and listen in with no tap here.
  bool _outgoing = false;

  /// Bumped when a call ends, so an [_startAudio] still awaiting a platform
  /// call notices and never opens the microphone for a call that is over.
  int _callGen = 0;

  final _stateController = StreamController<CallState>.broadcast();
  final _incomingCallController = StreamController<CallSignalMessage>.broadcast();

  Stream<CallState> get callStateStream => _stateController.stream;
  Stream<CallSignalMessage> get incomingCallStream => _incomingCallController.stream;

  CallState get state => _state;
  bool get muted => _muted;
  bool get speakerOn => _speakerOn;
  String? get remoteName => _remoteName;

  StreamSubscription? _micSub;

  /// Called directly by [MeshService] when an incoming payload starts with
  /// the CALL_SIG prefix. This is the ONLY way in: signals are deliberately
  /// not read off the chat stream, where a relayed SOS could carry one under
  /// the relaying neighbour's id.
  void handleRawSignal(String rawJson, String senderEndpointId) {
    final sig = CallSignalMessage.tryParse(rawJson);
    if (sig != null) _handleSignal(sig, senderEndpointId);
  }

  Future<void> _handleSignal(CallSignalMessage sig, String senderEndpointId) async {
    switch (sig.signal) {
      case CallSignal.invite:
        if (_state == CallState.idle) {
          _remotePeerId = senderEndpointId;
          _remoteName = sig.fromName;
          _outgoing = false;
          _setState(CallState.ringing);
          _incomingCallController.add(sig);
        } else {
          _sendSignal(CallSignal.reject, senderEndpointId);
        }
        break;
      case CallSignal.accept:
        if (_state == CallState.ringing &&
            _outgoing &&
            senderEndpointId == _remotePeerId) {
          _setState(CallState.active);
          await _startAudio();
        }
        break;
      case CallSignal.reject:
      case CallSignal.hangup:
        peerGone(senderEndpointId);
        break;
    }
  }

  /// End the call if [endpointId] is the other side of it. Used for a remote
  /// reject/hangup and by [MeshService] when the link drops: a peer that
  /// comes back gets a new endpoint id, so its hangup would no longer match
  /// and the microphone would stay open.
  void peerGone(String endpointId) {
    if (endpointId == _remotePeerId) _endCallLocally();
  }

  /// Initiate a call to [peer].
  Future<void> call(MeshPeer peer) async {
    if (_state != CallState.idle) return;
    _remotePeerId = peer.endpointId;
    _remoteName = peer.displayName;
    _outgoing = true;
    _setState(CallState.ringing);
    _sendSignal(CallSignal.invite, peer.endpointId);
  }

  /// Accept an incoming call.
  Future<void> accept() async {
    if (_state != CallState.ringing || _outgoing) return;
    _sendSignal(CallSignal.accept, _remotePeerId!);
    _setState(CallState.active);
    await _startAudio();
  }

  /// Reject an incoming call.
  void reject() {
    if (_state != CallState.ringing) return;
    _sendSignal(CallSignal.reject, _remotePeerId!);
    _endCallLocally();
  }

  /// Hang up the current call.
  Future<void> hangUp() async {
    final peerId = _remotePeerId;
    if (peerId == null) return; // idle, or already ending
    _sendSignal(CallSignal.hangup, peerId);
    await _endCallLocally();
  }

  void toggleMute() {
    _muted = !_muted;
    _stateController.add(_state);
  }

  Future<void> toggleSpeaker() async {
    _speakerOn = !_speakerOn;
    try {
      await _audioChannel.invokeMethod('setSpeaker', {'on': _speakerOn});
    } catch (e) {
      debugPrint('MeshCallService: setSpeaker error $e');
    }
    _stateController.add(_state);
  }

  Future<void> _startAudio() async {
    debugPrint('MeshCallService: _startAudio called');
    final gen = _callGen;
    final hasPerm = await _recorder.hasPermission();
    if (gen != _callGen) return;
    if (!hasPerm) {
      debugPrint('MeshCallService: no microphone permission');
      return;
    }

    try {
      // Start AudioTrack playback on the native side.
      await _audioChannel.invokeMethod('start', {
        'sampleRate': 8000,
        'numChannels': 1,
      });
      _audioStarted = true;
      debugPrint('MeshCallService: AudioTrack started');
    } catch (e) {
      debugPrint('MeshCallService: AudioTrack start failed: $e');
      return;
    }
    if (gen != _callGen) return _stopAudio();

    // Default to speaker for mesh calls (user holds phone in front, not at ear).
    try {
      await _audioChannel.invokeMethod('setSpeaker', {'on': true});
    } catch (_) {}
    if (gen != _callGen) return _stopAudio();

    // Start recording and stream mic PCM chunks to the peer.
    try {
      final stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 8000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          androidConfig: const AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceCommunication,
            audioManagerMode: AudioManagerMode.modeInCommunication,
            speakerphone: true,
          ),
        ),
      );
      if (gen != _callGen) {
        await _stopAudio();
        return;
      }
      _micSub = stream.listen((data) {
        if (!_muted && _remotePeerId != null) {
          _sendAudioChunk(data);
        }
      });
      debugPrint('MeshCallService: recorder stream started');
    } catch (e) {
      debugPrint('MeshCallService: recorder start failed: $e');
    }
  }

  void feedIncomingAudio(Uint8List data, String senderEndpointId) {
    if (_state != CallState.active || !_audioStarted) return;
    if (senderEndpointId != _remotePeerId) return;
    _audioChannel.invokeMethod('feed', {'data': data}).catchError((e) {
      debugPrint('MeshCallService: audio feed error $e');
    });
  }

  void _sendSignal(CallSignal sig, String targetId) {
    final env = CallSignalMessage(
      signal: sig,
      fromId: meshService.userName,
      fromName: meshService.userName
          .replaceFirst(kMeshPeerPrefix, ''),
    );
    meshService.sendMessage(
      '$_signalPrefix${jsonEncode(env.toJson())}',
      targetEndpointId: targetId,
      echoSelf: false,
    );
  }

  void _sendAudioChunk(Uint8List data) {
    try {
      final prefix = utf8.encode(_audioPrefix);
      final packet = Uint8List(prefix.length + data.length);
      packet.setAll(0, prefix);
      packet.setAll(prefix.length, data);
      meshService.sendBytesToPeer(_remotePeerId!, packet);
    } catch (e) {
      debugPrint('MeshCallService: audio send error $e');
    }
  }

  Future<void> _endCallLocally() async {
    // Cleared before the first await: a signal arriving while audio is still
    // shutting down must not match the call that just ended.
    _callGen++;
    _remotePeerId = null;
    _remoteName = null;
    _outgoing = false;
    _muted = false;
    _setState(CallState.ended);
    await _stopAudio();
    await Future.delayed(const Duration(milliseconds: 300));
    _setState(CallState.idle);
    debugPrint('MeshCallService: call ended');
  }

  Future<void> _stopAudio() async {
    _audioStarted = false;
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    try {
      await _audioChannel.invokeMethod('stop');
    } catch (_) {}
  }

  void _setState(CallState s) {
    _state = s;
    _stateController.add(s);
  }

  Future<void> dispose() async {
    _micSub?.cancel();
    _stateController.close();
    _incomingCallController.close();
  }
}

final meshCallService = MeshCallService();
