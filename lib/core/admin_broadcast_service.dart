import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;
import 'dart:ui' show Locale;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../features/places/place.dart';
import '../features/places/places_store.dart';
import '../features/profile/districts_loader.dart';
import '../l10n/app_localizations.dart';
import 'audit_log.dart';
import 'bangla_numerals.dart';
import 'cloud_write.dart';
import 'firebase_auth_service.dart';
import 'local_notification_service.dart';

/// Up to three of [areas] in the reader's language, and how many more.
String areaLabel(
    AppLocalizations l10n, Map<String, String> names, List<String> areas) {
  final shown = areas.take(3).map((a) => names[a] ?? a).join(', ');
  return areas.length <= 3
      ? shown
      : l10n.consoleAreasMore(
          shown, numberForLocale(areas.length - 3, l10n.localeName));
}

class AdminMessage {
  final String id;
  final String text;
  final DateTime timestamp;
  bool isRead;

  /// English district names. Empty means the whole country.
  final List<String> areas;

  /// One phone in this many answers, so that the count of a big broadcast
  /// cannot use up the day's writes and shut out calls for help.
  final int oneIn;

  /// What this phone has told the sender: 0 nothing, 1 it arrived, 2 it was
  /// read. Kept on the phone only.
  int receipt;

  AdminMessage({
    required this.id,
    required this.text,
    required this.timestamp,
    this.isRead = false,
    this.areas = const [],
    this.oneIn = 1,
    this.receipt = 0,
  });

  /// Whether this phone should show it. When in doubt, yes: a warning too
  /// many is better than a missing one.
  bool covers(List<Place> places) =>
      areas.isEmpty ||
      places.isEmpty ||
      places.any((p) => p.mayBeIn(areas));

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'ts': timestamp.toIso8601String(),
        'isRead': isRead,
        // The key is left out for the whole country: rules from before areas
        // would refuse it.
        if (areas.isNotEmpty) 'areas': areas,
        if (oneIn > 1) 'oneIn': oneIn,
      };

  factory AdminMessage.fromJson(Map<String, dynamic> json) => AdminMessage(
        id: json['id'] as String? ?? '',
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['ts'] as String? ?? '') ?? DateTime.now(),
        isRead: json['isRead'] as bool? ?? false,
        // Anything unreadable counts as the whole country.
        areas: json['areas'] is List
            ? (json['areas'] as List).whereType<String>().toList()
            : const [],
        oneIn: json['oneIn'] is int && json['oneIn'] as int > 1
            ? json['oneIn'] as int
            : 1,
        receipt: json['receipt'] is int ? json['receipt'] as int : 0,
      );
}

/// What happened to a broadcast the admin sent.
typedef BroadcastResult = WriteResult;

class AdminBroadcastService extends ChangeNotifier {
  AdminBroadcastService({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
    this.sendTimeout = const Duration(seconds: 8),
  })  : _injectedFirestore = firestore,
        _auth = auth ?? firebaseAuthService,
        _log = AuditLog(firestore: firestore, auth: auth);

  final FirebaseAuthService _auth;
  final AuditLog _log;

  /// How long [addMessage] waits for the server before reporting `queued`.
  final Duration sendTimeout;

  static const _fileName = 'admin_broadcasts.json';
  static const _collection = 'broadcasts';
  static const _receipts = 'receipts';

  /// Older broadcasts are not counted any more: a new install would otherwise
  /// answer every one there ever was.
  static const _countedFor = Duration(days: 7);

  /// About how many of the listed phones are asked to answer. Only people who
  /// agreed are listed. Even if that is one in a hundred, all phones together
  /// write about 5,000 times, a quarter of the free plan's day.
  static const _answers = 25;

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
  List<Place> _places = const [];

  /// What this phone shows: the broadcasts for its saved places. An admin sees
  /// every one.
  List<AdminMessage> get messages => _auth.isAdminDevice
      ? _messages
      : [
          for (final m in _messages)
            if (m.covers(_places)) m,
        ];

  int get unreadCount => messages.where((m) => !m.isRead).length;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  Future<File> _file() async {
    final dir = debugFilesDirOverride ??
        (await getApplicationDocumentsDirectory()).path;
    return File('$dir/$_fileName');
  }

  Future<void>? _starting;
  Future<void> initialize() => _starting ??= _start();

  Future<void> _start() async {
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
    _places = await PlacesStore.load();
    PlacesStore.changes.addListener(refreshPlaces);
    _initialized = true;
    notifyListeners();
    _subscribeFirestore();
  }

  /// Read the saved places again. The district in the profile, which stands in
  /// for them, can change without telling anybody.
  Future<void> refreshPlaces() async {
    _places = await PlacesStore.load();
    notifyListeners();
    _acknowledge();
  }

  /// Listen for broadcasts sent from any admin device. The local JSON
  /// cache (loaded above) paints instantly on cold start; this stream
  /// keeps it live. Best-effort — offline devices just stay on local data.
  void _subscribeFirestore() {
    _firestoreSub?.cancel();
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

  /// The server cuts off a phone without an account. Call when it has one.
  void resubscribe() {
    if (_initialized) _subscribeFirestore();
  }

  void _mergeFirestoreSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    if (!snap.metadata.isFromCache && !snap.metadata.hasPendingWrites) {
      // Refused after the app was closed, so nobody took it back out.
      final sent = {for (final d in snap.docs) d.id};
      _messages.removeWhere((m) => !sent.contains(m.id));
    }
    // Not every message this phone does not hold is new: the person may have
    // cleared the list, and an old "leave now" must not ring again.
    final added = {
      for (final c in snap.docChanges)
        if (c.type == DocumentChangeType.added) c.doc.id,
    };
    final fresh = <AdminMessage>[];
    for (final doc in snap.docs) {
      final incoming = AdminMessage.fromJson(doc.data());
      final index = _messages.indexWhere((m) => m.id == incoming.id);
      if (index == -1) {
        _messages.add(incoming);
        if (added.contains(doc.id)) fresh.add(incoming);
      } else {
        // Preserve local read state — Firestore doesn't track per-device
        // read/unread, that's purely a local concern.
        incoming.isRead = _messages[index].isRead;
        incoming.receipt = _messages[index].receipt;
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
    final arrived = isFirstSnapshot || snap.metadata.hasPendingWrites
        ? const <AdminMessage>[]
        : fresh;
    // Nothing to look up first, so nothing may delay these.
    for (final msg in arrived.where((m) => m.areas.isEmpty)) {
      _show(msg, msg.text);
    }
    unawaited(_checkAreas([
      for (final m in arrived)
        if (m.areas.isNotEmpty) m,
    ], delivered: !snap.metadata.isFromCache));
  }

  void _show(AdminMessage msg, String body) =>
      unawaited(localNotificationService.show(
        id: _notificationId(msg.id),
        title: notificationTitle,
        body: body,
      ));

  Future<void> _checkAreas(List<AdminMessage> arrived,
      {required bool delivered}) async {
    _places = await PlacesStore.load();
    notifyListeners();
    for (final msg in arrived.where((m) => m.covers(_places))) {
      // The names matter: a phone with no place chosen gets it too. In Bangla,
      // like the title.
      var body = msg.text;
      try {
        body = '${areaLabel(lookupAppLocalizations(const Locale('bn')), await districtNames('bn'), msg.areas)}: $body';
      } catch (e) {
        debugPrint('AdminBroadcastService: area names not read: $e');
      }
      _show(msg, body);
    }
    if (delivered) _acknowledge();
  }

  /// The one receipt this account may have for [broadcast]. A hash, so that
  /// the sender can count receipts without learning whose they are.
  @visibleForTesting
  static String receiptId(String broadcast, String uid) => [
        for (final b in const DartSha256()
            .hashSync(utf8.encode('$broadcast:$uid'))
            .bytes)
          b.toRadixString(16).padLeft(2, '0'),
      ].join();

  /// Tell the sender's count what arrived here and what was read.
  void _acknowledge() {
    try {
      final uid = _auth.uid;
      if (uid == null || _auth.isAdminDevice) return;
      var changed = false;
      for (final m in messages) {
        final stage = m.isRead ? 2 : 1;
        final id = receiptId(m.id, uid);
        if (m.receipt >= stage ||
            // The id is a hash, so this picks phones evenly.
            int.parse(id.substring(0, 7), radix: 16) % m.oneIn != 0 ||
            DateTime.now().difference(m.timestamp) > _countedFor) {
          continue;
        }
        m.receipt = stage;
        changed = true;
        unawaited(_firestore
            .collection(_collection)
            .doc(m.id)
            .collection(_receipts)
            .doc(id)
            .set({'seen': m.isRead}).catchError((Object e) =>
                debugPrint('AdminBroadcastService: receipt refused: $e')));
      }
      if (changed) unawaited(_save());
    } catch (e) {
      // No Firebase app: nobody to tell.
      debugPrint('AdminBroadcastService: no receipt: $e');
    }
  }

  /// On about how many phones a broadcast arrived and was read, or null when that
  /// cannot be asked now. Admins only.
  Future<({int delivered, int seen})?> reach(String id) async {
    try {
      final all =
          _firestore.collection(_collection).doc(id).collection(_receipts);
      final [delivered, seen] = await Future.wait([
        all.count().get(),
        all.where('seen', isEqualTo: true).count().get(),
      ]).timeout(sendTimeout);
      final oneIn =
          _messages.where((m) => m.id == id).firstOrNull?.oneIn ?? 1;
      return (
        delivered: (delivered.count ?? 0) * oneIn,
        seen: (seen.count ?? 0) * oneIn,
      );
    } catch (e) {
      debugPrint('AdminBroadcastService: reach not read: $e');
      return null;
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

  /// Send a broadcast, to [areas] or the whole country, and say what became of
  /// it. A message the server refuses is taken back out of [messages], so the
  /// sent log never lists it — also when the refusal only arrives after
  /// [sendTimeout].
  ///
  /// [phones] is how many are listed, see [_answers].
  Future<BroadcastResult> addMessage(String text,
      {List<String> areas = const [], int phones = 0}) async {
    await initialize();
    final msg = AdminMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: text,
      timestamp: DateTime.now(),
      isRead: false,
      areas: areas,
      oneIn: max(1, (phones / _answers).ceil()),
    );
    _messages.insert(0, msg);
    await _save();
    notifyListeners();
    return cloudWrite(() {
      final batch = _firestore.batch();
      // The rules accept a broadcast only together with its log entry.
      _log.add(batch, msg.id, AuditAction.broadcast, msg.id,
          detail: String.fromCharCodes(text.runes.take(100)));
      batch.set(_firestore.collection(_collection).doc(msg.id), msg.toJson());
      return batch.commit();
    }, wait: sendTimeout, onRefused: () async {
      _messages.removeWhere((m) => m.id == msg.id);
      await _save();
      notifyListeners();
    });
  }

  Future<void> markAllAsRead() async {
    await initialize();
    var changed = false;
    for (final m in messages) {
      if (!m.isRead) {
        m.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      await _save();
      notifyListeners();
      _acknowledge();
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
    _acknowledge();
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final raw = jsonEncode([
        for (final m in _messages) {...m.toJson(), 'receipt': m.receipt},
      ]);
      // In one go: two writes at once can leave half a file.
      f.writeAsStringSync(raw);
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
    PlacesStore.changes.removeListener(refreshPlaces);
    _firestoreSub?.cancel();
    super.dispose();
  }
}

final AdminBroadcastService adminBroadcastService = AdminBroadcastService();
