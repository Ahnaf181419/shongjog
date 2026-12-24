import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show FlutterLocalNotificationsPlugin;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/local_notification_service.dart';
import '../../core/firebase_auth_service.dart' show stableUserId;
import '../../core/locale_controller.dart';
import '../../core/pending_sms_service.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_check_in.dart' show phoneKey;
import '../mesh_comm/mesh_service.dart';
import '../safe_beacon/safety_status_service.dart';
import '../safe_beacon/sms_queue.dart' show SmsQueue;
import '../shelter/nearest_shelter.dart' show haversineKm;
import 'emergency_actions.dart';
import 'sos_sms_template.dart';

typedef Fix = ({double lat, double lon});

/// What has to survive the app being killed in the middle of an SOS.
class SosRecord {
  SosRecord({
    required this.id,
    required this.at,
    required this.name,
    required this.family,
    this.firstParts = 0,
    this.where,
  });

  /// Also the report id of the first message in the SMS queue.
  final String id;
  final DateTime at;

  /// Who is asking for help.
  final String name;
  final List<Person> family;

  /// What the first message costs per person, in SMS.
  final int firstParts;

  /// Where the family was last told to look.
  Fix? where;

  /// The phone's SMS app was opened instead, so nothing is known about what
  /// left, and nothing can be sent without the person.
  bool handedOff = false;

  /// Phones the radio confirmed the first message for.
  final Set<String> told = {};
  int updates = 0;
  int messages = 0;
  int parts = 0;
  DateTime? lastUpdate;

  String encode() => jsonEncode({
        'id': id,
        'at': at.toIso8601String(),
        'name': name,
        'family': [
          for (final p in family) {'name': p.name, 'phone': p.phone},
        ],
        'firstParts': firstParts,
        if (where case final w?) 'where': [w.lat, w.lon],
        'handedOff': handedOff,
        'told': told.toList(),
        'updates': updates,
        'messages': messages,
        'parts': parts,
        'lastUpdate': lastUpdate?.toIso8601String(),
      });

  /// Throws on anything [encode] did not write.
  factory SosRecord.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final where = j['where'] as List?;
    return SosRecord(
      id: j['id'] as String,
      at: DateTime.parse(j['at'] as String),
      name: j['name'] as String,
      family: [
        for (final p in j['family'] as List)
          (name: p['name'] as String, phone: p['phone'] as String),
      ],
      firstParts: j['firstParts'] as int,
      where: where == null
          ? null
          : (
              lat: (where[0] as num).toDouble(),
              lon: (where[1] as num).toDouble()
            ),
    )
      ..handedOff = j['handedOff'] as bool
      ..told.addAll((j['told'] as List).cast<String>())
      ..updates = j['updates'] as int
      ..messages = j['messages'] as int
      ..parts = j['parts'] as int
      ..lastUpdate = DateTime.tryParse(j['lastUpdate'] as String? ?? '');
  }
}

/// Whether the family should hear about the position again.
bool sosUpdateDue(SosRecord r, Fix? here, DateTime now) {
  if (r.updates >= SosSession.maxUpdates) return false;
  if (now.difference(r.lastUpdate ?? r.at) >= SosSession.updateEvery) {
    return true;
  }
  if (here == null) return false;
  final before = r.where;
  return before == null ||
      haversineKm(before.lat, before.lon, here.lat, here.lon) >
          SosSession.movedKm;
}

/// One SOS, from the first message to "I am safe now" or "stop".
///
/// ponytail: updates run on a timer in the open app. Android may pause that
/// when the screen is off, which the session notices and says. Running for
/// certain needs a foreground service with its own permission.
class SosSession extends ChangeNotifier {
  SosSession({
    Future<Fix?> Function()? locate,
    DateTime Function()? now,
  })  : _locate = locate ?? (() => quickLocation(ask: false)),
        _now = now ?? DateTime.now;

  final Future<Fix?> Function() _locate;
  final DateTime Function() _now;

  static const maxUpdates = 6;
  static const movedKm = 0.2;
  static const updateEvery = Duration(minutes: 10);

  /// How often to look where the phone is. GPS costs battery that this person
  /// may need for a call.
  static const checkEvery = Duration(minutes: 2);

  /// After this a session is history: nobody should be offered to resume it.
  static const maxAge = Duration(hours: 24);

  static const prefKey = 'sos_session';
  static const _noteId = 999003; // 999002 is the lock-screen card

  SosRecord? _record;
  SosRecord? get record => _record;

  /// Found from an earlier run of the app. Sends nothing until [resume].
  bool interrupted = false;

  /// Messages of an [interrupted] session wait in the queue and go by
  /// themselves. Otherwise [resume] sends them.
  bool lateWaiting = false;

  /// The first message is on its way to the radio.
  bool sending = false;

  /// The latest update did not leave the phone, or the phone does not know
  /// where it is.
  bool updateFailed = false;
  bool noLocation = false;

  /// A stretch in which Android held the app still, so nothing was sent.
  (DateTime, DateTime)? gap;

  Timer? _timer;
  AppLifecycleListener? _life;
  DateTime? _lastCheck;
  bool _checking = false;
  int _failures = 0;

  /// The family's numbers could not all be read. Tried again until they are.
  bool familyUnread = false;
  int _reads = 0;

  bool get watching {
    final r = _record;
    return r != null &&
        !interrupted &&
        !r.handedOff &&
        r.updates < maxUpdates;
  }

  /// Text 999 and the family. The screen has already counted down.
  Future<SmsReport?> start(Fix? here) async {
    final old = _record;
    if (old != null) {
      if (!interrupted) return null;
      await _forget(old);
    }
    final (people: family, :complete) = await EmergencyActions.readFamily();
    familyUnread = !complete;
    _reads = 0;
    var name = '', phone = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      name = prefs.getString('user_name')?.trim() ?? '';
      phone = prefs.getString('user_phone')?.trim() ?? '';
    } catch (e) {
      debugPrint('SosSession: profile unavailable: ${e.runtimeType}');
    }
    final at = _now();
    final body = sosSmsBody(
        name: name, phone: phone, lat: here?.lat, lon: here?.lon, at: at);
    final r = _record = SosRecord(
      id: 'sos-${at.microsecondsSinceEpoch}',
      at: at,
      name: name,
      family: family,
      firstParts: smsParts(body),
      where: here,
    );
    interrupted = false;
    sending = true;
    updateFailed = false;
    noLocation = here == null;
    gap = null;
    _failures = 0;
    _lastCheck = at;
    _listen();
    notifyListeners();
    // Before the first message, so that a kill half-way is still shown.
    unawaited(_save());
    try {
      final report = await EmergencyActions.sendSos(body,
          reportId: r.id, family: [for (final p in family) p.phone]);
      r.handedOff = report.handedOff;
      return report;
    } finally {
      sending = false;
      // Whatever went wrong, the family must keep hearing where to look.
      if (_record == r) {
        _sync();
        unawaited(_save());
        notifyListeners();
        _arm();
      }
    }
  }

  /// Look for a session from an earlier run. True when there is one, and the
  /// person has to say what happens to it.
  Future<bool> restore() async {
    if (_record != null) return interrupted;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefKey);
      if (raw == null || _record != null) return interrupted;
      final SosRecord r;
      try {
        r = SosRecord.decode(raw);
      } catch (_) {
        await prefs.remove(prefKey);
        return false;
      }
      if (!SmsQueue.clockWasUnset(r.at) && _now().difference(r.at) >= maxAge) {
        await prefs.remove(prefKey);
        return false;
      }
      final waiting = await pendingSmsService
          .waitingFor(r.id)
          .timeout(const Duration(seconds: 2), onTimeout: () => {});
      if (_record != null) return interrupted;
      _record = r;
      interrupted = true;
      lateWaiting = waiting.isNotEmpty;
      _listen();
      _sync();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('SosSession: restore failed: ${e.runtimeType}');
      return false;
    }
  }

  /// The person chose to go on with an interrupted session.
  void resume() {
    final r = _record;
    if (r == null || !interrupted) return;
    interrupted = false;
    unawaited(_sendMissing(r));
    _lastCheck = _now();
    notifyListeners();
    unawaited(check());
  }

  /// Android may have killed the app before the first message was in the queue.
  Future<void> _sendMissing(SosRecord r) async {
    if (r.handedOff) return;
    try {
      final waiting = await pendingSmsService.waitingFor(r.id);
      final missing = [
        for (final phone in {
          EmergencyActions.police,
          for (final p in r.family) p.phone,
        })
          if (!r.told.contains(phone) && !waiting.contains(phone)) phone,
      ];
      if (missing.isEmpty || _record != r) return;
      final report = await pendingSmsService.sendNow(
        sosSmsBody(
            name: r.name,
            phone: '',
            lat: r.where?.lat,
            lon: r.where?.lon,
            at: r.at),
        missing,
        reportId: r.id,
      );
      if (_record != r) return;
      r.handedOff = report.handedOff;
      _sync();
      unawaited(_save());
      notifyListeners();
    } catch (e) {
      debugPrint('SosSession: not sent again: ${e.runtimeType}');
    }
  }

  /// Coordinators and nearby phones may still hold an "in danger" from before
  /// the SOS, and would search in vain.
  Future<void> _reportSafe(String name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final report = SafetyReport(
        id: 'safe-${DateTime.now().microsecondsSinceEpoch}',
        userId: await stableUserId(prefs),
        userName: name.isEmpty ? null : name,
        userPhone: prefs.getString('user_phone') ?? '',
        status: SafetyReport.safeStatus,
        timestamp: DateTime.now(),
      );
      safetyStatusService.setMyReport(report);
      meshService.ensureRelayEngine();
      meshService.sendMessage('SAFE:${jsonEncode(report.toJson())}',
          echoSelf: false);
    } catch (e) {
      debugPrint('SosSession: safe not reported: ${e.runtimeType}');
    }
  }

  /// End it. With [safe] the family gets one closing message; whatever of the
  /// SOS had not left yet is dropped either way, so that "help" can never
  /// arrive after "safe". Null when nobody was told.
  Future<SmsReport?> finish({required bool safe}) async {
    final r = _record;
    if (r == null) return null;
    _record = null;
    interrupted = false;
    _timer?.cancel();
    pendingSmsService.removeListener(_onSms);
    _life?.dispose();
    _life = null;
    unawaited(_dropNote());
    notifyListeners();
    if (safe) unawaited(_reportSafe(r.name));
    SmsReport? report;
    try {
      await _forget(r);
      if (safe && r.family.isNotEmpty) {
        report = await pendingSmsService.sendNow(
          sosOverSmsBody(r.name, at: _now()),
          [for (final p in r.family) p.phone],
          reportId: '${r.id}-safe',
        );
      }
    } finally {
      // Last: killed before this, the app asks again instead of forgetting.
      if (_record == null) await _save();
    }
    return report;
  }

  /// A slow disk must not hold up the message that follows.
  static Future<void> _forget(SosRecord r) => pendingSmsService
      .forget(r.id)
      .timeout(const Duration(seconds: 2), onTimeout: () {});

  /// Look where the phone is, and tell the family if it matters.
  @visibleForTesting
  Future<void> check() async {
    final r = _record;
    if (r == null || !watching || _checking) return;
    _checking = true;
    try {
      final now = _now();
      final last = _lastCheck;
      if (last != null && now.difference(last) > updateEvery + checkEvery) {
        gap = (last, now);
      }
      _lastCheck = now;
      await _lookAgain(r);
      if (_record != r || r.family.isEmpty) return;
      final here = await _locate();
      noLocation = here == null;
      if (_record != r || !sosUpdateDue(r, here, now)) return;
      final body = sosUpdateSmsBody(r.name, here?.lat, here?.lon,
          at: now, last: r.updates + 1 == maxUpdates);
      final sent = await pendingSmsService
          .sendOnce(body, [for (final p in r.family) p.phone]);
      if (_record != r) return;
      updateFailed = sent.isEmpty;
      if (sent.isEmpty) {
        _failures++;
        return;
      }
      _failures = 0;
      r
        ..updates += 1
        ..messages += sent.length
        ..parts += sent.length * smsParts(body)
        ..lastUpdate = now;
      if (here != null) r.where = here;
      unawaited(_save());
    } finally {
      _checking = false;
      if (_record == r) {
        notifyListeners();
        _arm();
      }
    }
  }

  /// Tell the people who were not on the list when the SOS went out: saved
  /// since, or in a store that did not answer in time.
  Future<void> _lookAgain(SosRecord r) async {
    final (:people, :complete) = await EmergencyActions.readFamily(
        within: const Duration(seconds: 10));
    if (_record != r) return;
    familyUnread = !complete;
    _reads++;
    final known = {for (final p in r.family) phoneKey(p.phone)};
    final late = [
      for (final p in people)
        if (known.add(phoneKey(p.phone))) p,
    ];
    if (late.isEmpty) return;
    r.family.addAll(late);
    unawaited(_save());
    await pendingSmsService.sendNow(
      sosSmsBody(
          name: r.name,
          phone: '',
          lat: r.where?.lat,
          lon: r.where?.lon,
          at: r.at),
      [for (final p in late) p.phone],
      reportId: r.id,
    );
  }

  void _arm() {
    _timer?.cancel();
    if (!watching) return;
    // No signal for a while: trying every two minutes only drains the battery.
    final wait = familyUnread && _reads < 6
        ? const Duration(seconds: 10)
        : _failures < 3
            ? checkEvery
            : updateEvery;
    _timer = Timer(wait,
        () => unawaited(check()));
  }

  void _listen() {
    pendingSmsService.removeListener(_onSms);
    pendingSmsService.addListener(_onSms);
    _life ??= AppLifecycleListener(onHide: _onHide, onResume: _onResume);
  }

  void _onSms() {
    if (!_sync()) return;
    unawaited(_save());
    notifyListeners();
  }

  /// Copy what the radio confirmed since. True when that was something new.
  bool _sync() {
    final r = _record;
    if (r == null) return false;
    var changed = false;
    for (final phone in [
      EmergencyActions.police,
      for (final p in r.family) p.phone,
    ]) {
      if (!pendingSmsService.wasSent(r.id, phone) || !r.told.add(phone)) continue;
      r.messages++;
      r.parts += r.firstParts;
      changed = true;
    }
    return changed;
  }

  /// Nobody looks at a screen that is off, so say it where it is seen.
  void _onHide() {
    if (!watching || _record!.family.isEmpty) return;
    final l10n = lookupAppLocalizations(Locale(localeController.languageCode));
    unawaited(localNotificationService.show(
        id: _noteId, title: l10n.sosIsOn, body: l10n.sosAwayBody));
  }

  void _onResume() {
    unawaited(_dropNote());
    final last = _lastCheck;
    if (last == null || _now().difference(last) >= checkEvery) {
      unawaited(check());
    }
  }

  static Future<void> _dropNote() async {
    try {
      await FlutterLocalNotificationsPlugin().cancel(id: _noteId);
    } catch (_) {
      // Swiping it away works too.
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final r = _record;
      if (r == null) {
        await prefs.remove(prefKey);
      } else {
        await prefs.setString(prefKey, r.encode());
      }
    } catch (e) {
      debugPrint('SosSession: save failed: ${e.runtimeType}');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life?.dispose();
    pendingSmsService.removeListener(_onSms);
    super.dispose();
  }
}

/// App-wide: a session outlives any screen that shows it.
final SosSession sosSession = SosSession();
