import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'local_notification_service.dart';

class AdminMessage {
  final String id;
  final String text;
  final DateTime timestamp;
  bool isRead;

  AdminMessage({
    required this.id,
    required this.text,
    required this.timestamp,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'ts': timestamp.toIso8601String(),
        'isRead': isRead,
      };

  factory AdminMessage.fromJson(Map<String, dynamic> json) => AdminMessage(
        id: json['id'] as String? ?? '',
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['ts'] as String? ?? '') ?? DateTime.now(),
        isRead: json['isRead'] as bool? ?? false,
      );
}

/// What happened to a broadcast the admin sent.
enum BroadcastResult {
  /// The server accepted it.
  sent,

  /// No answer yet (usually offline). Firestore keeps it and sends it later.
  queued,

  /// It was not sent and will not be.
  failed,
}

class AdminBroadcastService extends ChangeNotifier {
  AdminBroadcastService({
    FirebaseFirestore? firestore,
    this.sendTimeout = const Duration(seconds: 8),
  }) : _injectedFirestore = firestore;

  /// How long [addMessage] waits for the server before reporting `queued`.
  /// Offline, a Firestore write never completes, so it cannot just be awaited.
  final Duration sendTimeout;

  static const _fileName = 'admin_broadcasts.json';
  static const _collection = 'broadcasts';

  /// Tray-notification title for an incoming broadcast. Bangla, matching
  /// the rest of the notification surface — this string is rendered by
  /// Android outside any [BuildContext], so it can't come from
  /// AppLocalizations.
  static const String notificationTitle = 'জরুরি ঘোষণা';

  @visibleForTesting
  static String? debugFilesDirOverride;

  // Resolved lazily via [_firestore] below — see the same note in
  // CampaignRequestService for why this can't be an eager field.
  final FirebaseFirestore? _injectedFirestore;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSub;

  /// The first snapshot off a Firestore stream is a full replay of the
  /// collection, not a set of new events — see [_mergeFirestoreSnapshot].
  bool _seenFirstSnapshot = false;

  List<AdminMessage> _messages = [];
  List<AdminMessage> get messages => _messages;

  int get unreadCount => _messages.where((m) => !m.isRead).length;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  Future<File> _file() async {
    final dir = debugFilesDirOverride ??
        (await getApplicationDocumentsDirectory()).path;
    return File('$dir/$_fileName');
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final f = await _file();
      if (await f.exists()) {
        final raw = await f.readAsString();
        final list = jsonDecode(raw) as List;
        _messages = list
            .map((e) => AdminMessage.fromJson(e as Map<String, dynamic>))
            .toList();
        _messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      }
    } catch (e) {
      debugPrint('AdminBroadcastService init failed: $e');
    }
    _initialized = true;
    notifyListeners();
    _subscribeFirestore();
  }

  /// Listen for broadcasts sent from any admin device. The local JSON
  /// cache (loaded above) paints instantly on cold start; this stream
  /// keeps it live. Best-effort — offline devices just stay on local data.
  void _subscribeFirestore() {
    try {
      _firestoreSub = _firestore
          .collection(_collection)
          .snapshots()
          .listen(_mergeFirestoreSnapshot, onError: (e) {
        debugPrint('AdminBroadcastService Firestore stream failed: $e');
      });
    } catch (e) {
      debugPrint('AdminBroadcastService Firestore subscribe failed: $e');
    }
  }

  void _mergeFirestoreSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final fresh = <AdminMessage>[];
    for (final doc in snap.docs) {
      final incoming = AdminMessage.fromJson(doc.data());
      final index = _messages.indexWhere((m) => m.id == incoming.id);
      if (index == -1) {
        _messages.add(incoming);
        fresh.add(incoming);
      } else {
        // Preserve local read state — Firestore doesn't track per-device
        // read/unread, that's purely a local concern.
        incoming.isRead = _messages[index].isRead;
        _messages[index] = incoming;
      }
    }
    _messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    unawaited(_save());
    notifyListeners();

    // Raise a tray notification only for broadcasts that genuinely arrived
    // from another device just now. Three things are deliberately excluded:
    //
    //  - the FIRST snapshot, which replays the whole collection and would
    //    otherwise fire one notification per historical broadcast on every
    //    cold start;
    //  - `hasPendingWrites`, the local echo of this device's own
    //    `addMessage` write, which would notify an admin about their own
    //    broadcast the instant they sent it;
    //  - anything already in `_messages`, so a stream reconnect that
    //    re-delivers the collection stays silent.
    final isFirstSnapshot = _seenFirstSnapshot == false;
    _seenFirstSnapshot = true;
    if (isFirstSnapshot || snap.metadata.hasPendingWrites) return;
    for (final msg in fresh) {
      unawaited(localNotificationService.show(
        id: _notificationId(msg.id),
        title: notificationTitle,
        body: msg.text,
      ));
    }
  }

  /// Collapse a message id (microseconds since epoch — far wider than the
  /// 32-bit id Android notifications take) into a stable non-negative int,
  /// so redelivering the same broadcast replaces its notification instead
  /// of stacking a duplicate.
  @visibleForTesting
  static int notificationId(String messageId) => _notificationId(messageId);

  static int _notificationId(String messageId) =>
      messageId.hashCode & 0x7fffffff;

  /// Send a broadcast and say what became of it. A message the server refuses
  /// is taken back out of [messages], so the sent log never lists it — also
  /// when the refusal only arrives after [sendTimeout].
  Future<BroadcastResult> addMessage(String text) async {
    await initialize();
    final msg = AdminMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: text,
      timestamp: DateTime.now(),
      isRead: false,
    );
    _messages.insert(0, msg);
    await _save();
    notifyListeners();
    try {
      return await _firestore
          .collection(_collection)
          .doc(msg.id)
          .set(msg.toJson())
          .then((_) => BroadcastResult.sent, onError: (Object e) async {
        debugPrint('AdminBroadcastService: broadcast rejected: $e');
        _messages.removeWhere((m) => m.id == msg.id);
        await _save();
        notifyListeners();
        return BroadcastResult.failed;
      }).timeout(sendTimeout, onTimeout: () => BroadcastResult.queued);
    } catch (e) {
      // No Firebase app at all: nothing was queued.
      debugPrint('AdminBroadcastService: Firestore submit failed: $e');
      return BroadcastResult.failed;
    }
  }

  Future<void> markAllAsRead() async {
    await initialize();
    var changed = false;
    for (final m in _messages) {
      if (!m.isRead) {
        m.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      await _save();
      notifyListeners();
    }
  }

  /// Mark a single message read (audit F5, 2026-09-08). Used by the
  /// notifications screen when the user taps a specific tile — the
  /// "mark all on open" path used to make per-tile taps meaningless.
  Future<void> markRead(String id) async {
    await initialize();
    final i = _messages.indexWhere((m) => m.id == id);
    if (i < 0 || _messages[i].isRead) return;
    _messages[i].isRead = true;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final raw = jsonEncode(_messages.map((m) => m.toJson()).toList());
      await f.writeAsString(raw);
    } catch (e) {
      debugPrint('AdminBroadcastService save failed: $e');
    }
  }

  Future<void> clear() async {
    _messages.clear();
    try {
      final f = await _file();
      if (await f.exists()) {
        await f.delete();
      }
    } catch (e) { debugPrint("[Catch] admin_broadcast: $e"); }
    notifyListeners();
  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    super.dispose();
  }
}

final AdminBroadcastService adminBroadcastService = AdminBroadcastService();
