import 'dart:async';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant, Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/bangla_numerals.dart';
import '../../core/local_notification_service.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../places/place.dart';
import '../places/places_store.dart';
import '../planner/our_plan.dart';
import '../voice/tts_service.dart';
import 'bmd_service.dart';
import 'cap_alert.dart';
import 'warning_delivery.dart';

/// Read danger warnings aloud. On unless the person turned it off.
const speakDangerKey = 'pref_speak_danger';

/// When BMD last answered, in milliseconds. Home writes it too.
const lastAnswerKey = 'feed_bmd_at';
const _answerKey = 'feed_bmd';
const _recordKey = 'warning_record';
const _failsKey = 'warning_check_fails';
const _remindedKey = 'pref_plan_reminded';
const _task = 'shongjog_warning_check';

bool get _android =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Ask Android to look for warnings about every 15 minutes, its minimum, also
/// when the app is closed. Call on every launch: `update` keeps the running
/// timer, where `replace` would start it over.
Future<void> scheduleWarningCheck() async {
  if (!_android) return;
  try {
    await Workmanager().initialize(warningCheckDispatcher);
    await Workmanager().registerPeriodicTask(
      _task,
      _task,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 1),
    );
  } catch (e) {
    debugPrint('[Warnings] could not schedule the check: $e');
  }
}

/// Where Android enters, in an isolate of its own with nothing set up.
@pragma('vm:entry-point')
void warningCheckDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((_, _) async {
    var ok = false;
    try {
      ok = await runWarningCheck(background: true);
    } catch (e) {
      debugPrint('[Warnings] background check failed: $e');
    }
    return _finished(ok);
  });
}

/// What to tell WorkManager. Each `false` doubles its wait, up to five hours,
/// so a long outage would leave this phone deaf after it. After three quick
/// tries go back to the 15 minute rhythm.
Future<bool> _finished(bool ok) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final fails = ok ? 0 : (prefs.getInt(_failsKey) ?? 0) + 1;
    await prefs.setInt(_failsKey, fails % 4);
    return fails % 4 == 0;
  } catch (_) {
    return true;
  }
}

/// Look at the official warnings and tell the person what is new.
///
/// In the app, call it after a refresh, or when places change: it reads the
/// answer Home stored, and [here] is where the phone is. In the [background]
/// it asks BMD itself, for the saved places only. False when there was no
/// usable answer, or only part of one: then nothing is called over.
Future<bool> runWarningCheck({
  bool background = false,
  Place? here,
  @visibleForTesting http.Client? client,
  @visibleForTesting DateTime? at,
}) async {
  if (!_android) return true;
  final now = at ?? DateTime.now();
  final prefs = await SharedPreferences.getInstance();

  if (background) {
    await prefs.reload();
    await remindPlan(prefs, now);
    final body = await BmdService.fetch(
      client: client,
      now: now,
      known: BmdService.parse(prefs.getString(_answerKey) ?? '') ?? const [],
    );
    if (body == null) return false;
    await prefs.setString(_answerKey, body);
    await prefs.setInt(lastAnswerKey, now.millisecondsSinceEpoch);
  }

  final told = await _alone(() async {
    // Each isolate keeps its own copy of the preferences. Without this the
    // app would not see what the background check announced.
    await prefs.reload();
    return _tell(prefs, now, here);
    // The open app need not wait: a background check does the same with a
    // newer answer, and the app asks again at its next refresh.
  }, wait: background);
  if (told == null) return false;
  final (toSpeak, complete) = told;

  // Outside the lock, and after the notification: speech is slow and may fail.
  if (toSpeak.isNotEmpty && (prefs.getBool(speakDangerKey) ?? true)) {
    final speech = speakWarning(toSpeak, wait: background);
    if (background) await speech;
  }
  return complete;
}

/// Decide, show, record. Returns what to read aloud and whether the answer was
/// complete, or null without a stored answer.
Future<(String, bool)?> _tell(
    SharedPreferences prefs, DateTime now, Place? here) async {
  final body = prefs.getString(_answerKey);
  final at = prefs.getInt(lastAnswerKey);
  final all = body == null ? null : BmdService.parse(body);
  final places = [...await PlacesStore.load(), ?here];
  final outdoors = await PlacesStore.worksOutdoors();
  await localeController.ensureLoaded();
  final locale = localeController.languageCode;

  final status = widgetStatus(
      all: at == null ? null : all,
      places: places,
      outdoors: outdoors,
      now: now,
      locale: locale);
  if (all == null || at == null) {
    await _writeWidget(prefs, status, 0);
    return null;
  }

  final before = DeliveryRecord.decode(prefs.getString(_recordKey));
  final age = now.difference(DateTime.fromMillisecondsSinceEpoch(at));
  final (notices, next) = decide(
    all: all,
    places: places,
    outdoors: outdoors,
    record: before,
    now: now,
    fresh: all.complete && age.abs() < const Duration(minutes: 20),
  );

  // Not every "no warning" may be shown. Part of an answer cannot say it. Nor
  // can a closed app, when there was one for where the phone was: nobody knows
  // where it is now. What is there stays, and turns into "check again" by its
  // own age.
  final elsewhere = here == null &&
      next.announced.values.any((w) =>
          w.places.contains(Place.hereId) && now.isBefore(w.expires));
  if (status.level != 'none' || (all.complete && !elsewhere)) {
    await _writeWidget(prefs, status, at);
  }

  final l10n = lookupAppLocalizations(Locale(locale));
  final failed = <Notice>[];
  final speech = <String>[];
  for (final n in notices) {
    final words = compose(n, l10n);
    if (!await _show(n, words, l10n)) {
      failed.add(n);
    } else if (n is WarningNotice &&
        !n.quiet &&
        n.level == WarningLoudness.danger) {
      speech.add(words.speech);
    }
  }

  // Shown first, recorded after. If Android kills us in between, the person
  // hears the warning twice; the other order could lose it without a sound.
  final record = withoutFailed(next, before, failed).encode();
  if (record != prefs.getString(_recordKey)) {
    await prefs.setString(_recordKey, record);
  }
  return (speech.join('\n'), all.complete);
}

/// Say once that things in the emergency bag have to be looked at again. In
/// the daytime, and again only when another date has come.
@visibleForTesting
Future<void> remindPlan(SharedPreferences prefs, DateTime now) async {
  if (now.hour < 9 || now.hour >= 20) return;
  try {
    final plan = await PlanStore.load();
    final due = [
      for (final id in plan.due(now)) '$id ${plan.checkAgain[id]}',
    ]..sort();
    final before = prefs.getStringList(_remindedKey) ?? const [];
    if (due.any((d) => !before.contains(d))) {
      await localeController.ensureLoaded();
      final locale = localeController.languageCode;
      final l10n = lookupAppLocalizations(Locale(locale));
      final shown = await _notify(
        l10n,
        WarningLoudness.info,
        id: LocalNotificationService.warningNotificationId('plan'),
        title: l10n.planCheckNow,
        body: l10n.planCheckDue(numberForLocale(due.length, locale)),
      );
      if (!shown) return;
    }
    await prefs.setStringList(_remindedKey, due);
  } catch (e) {
    debugPrint('[Warnings] no reminder: ${e.runtimeType}');
  }
}

Future<bool> _show(Notice n, Words words, AppLocalizations l10n) {
  const id = LocalNotificationService.warningNotificationId;
  final (loudness, key, warningId) = switch (n) {
    WarningNotice() => (n.level, n.alert.id, n.alert.id),
    AllClearNotice() => (
        WarningLoudness.prepare,
        'over ${n.ended.keys.first}',
        n.ended.keys.first,
      ),
    WeeklyNotice() => (WarningLoudness.info, 'weekly', null),
  };
  return _notify(
    l10n,
    loudness,
    id: id(key),
    warningId: warningId,
    title: words.title,
    body: words.body,
    note: words.note,
    until: n is WarningNotice ? n.alert.expires : null,
    quiet: n is WarningNotice && n.quiet,
    replaces: [
      ...switch (n) {
        WarningNotice() => n.replaces,
        AllClearNotice() => n.ended.keys,
        WeeklyNotice() => const <String>[],
      }.map(id),
    ],
  );
}

Future<bool> _notify(
  AppLocalizations l10n,
  WarningLoudness loudness, {
  required int id,
  required String title,
  required String body,
  String? note,
  String? warningId,
  DateTime? until,
  bool quiet = false,
  List<int> replaces = const [],
}) {
  final (name, description) = switch (loudness) {
    WarningLoudness.danger => (
        l10n.warnNotifyChannelDanger,
        l10n.warnNotifyChannelDangerDesc,
      ),
    WarningLoudness.prepare => (
        l10n.warnNotifyChannelPrepare,
        l10n.warnNotifyChannelPrepareDesc,
      ),
    WarningLoudness.info => (
        l10n.warnNotifyChannelInfo,
        l10n.warnNotifyChannelInfoDesc,
      ),
  };
  return localNotificationService.showWarning(
    id: id,
    loudness: loudness,
    channelName: name,
    channelDescription: description,
    title: title,
    body: body,
    note: note,
    warningId: warningId,
    until: until,
    quiet: quiet,
    replaces: replaces,
  );
}

/// Show what a warning looks and, with [loud], sounds like. False when the
/// phone would not show it.
Future<bool> sendTestWarning(AppLocalizations l10n, {bool loud = false}) async {
  if (!_android) return false;
  final shown = await _notify(
    l10n,
    loud ? WarningLoudness.danger : WarningLoudness.prepare,
    id: LocalNotificationService.warningNotificationId('test'),
    title: l10n.warnNotifyTestTitle,
    body: l10n.warnNotifyTestBody,
  );
  if (shown && loud) {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(speakDangerKey) ?? true) {
      unawaited(speakWarning(
          '${l10n.warnNotifyTestTitle}\n${l10n.warnNotifyTestBody}'));
    }
  }
  return shown;
}

/// Never throws. With [wait] it returns when the voice has finished: Android
/// tears the background isolate down as soon as the check returns, and the
/// voice with it.
Future<void> speakWarning(String text, {bool wait = false}) async {
  Future<void> speak() async {
    if (wait) await FlutterTts().awaitSpeakCompletion(true);
    // The Bangla voice also reads English; the English one skips Bangla.
    await TtsService().speak(text,
        locale: RegExp(r'[\u0980-\u09FF]').hasMatch(text) ? 'bn' : 'en');
  }

  try {
    // A voice engine that fails half-way never answers.
    await speak().timeout(const Duration(minutes: 3));
  } catch (e) {
    debugPrint('[Warnings] could not read aloud: ${e.runtimeType}');
  }
}

/// For the home screen widget, which is native code and reads these from the
/// `FlutterSharedPreferences` file, each with `flutter.` in front.
Future<void> _writeWidget(
    SharedPreferences prefs, WidgetStatus s, int checkedMs) async {
  await prefs.setString('widget_level', s.level);
  await prefs.setString('widget_title', s.title);
  await prefs.setInt('widget_until_ms', s.until?.millisecondsSinceEpoch ?? 0);
  await prefs.setInt('widget_checked_ms', checkedMs);
}

Future<void> _last = Future.value();

/// Run [work] when every earlier check of this isolate is done, and while no
/// other isolate has one running. Null when another one has and [wait] is
/// false.
Future<T?> _alone<T>(Future<T?> Function() work, {required bool wait}) {
  final mine = _last.then((_) => _locked(work, wait: wait));
  _last = mine.then((_) {}, onError: (_) {});
  return mine;
}

/// Only one isolate can create the file. (Operating system file locks do not
/// keep two isolates of the same process apart.) A file older than a minute
/// was left by a check that was killed. After ten seconds go ahead anyway: a
/// repeated warning is better than none.
Future<T?> _locked<T>(Future<T?> Function() work, {required bool wait}) async {
  final lock = File('${Directory.systemTemp.path}/shongjog_warning_check');
  for (var i = 0; i < 40; i++) {
    try {
      await lock.create(exclusive: true);
      break;
    } on FileSystemException {
      try {
        final age = DateTime.now().difference(await lock.lastModified());
        if (age.abs() > const Duration(minutes: 1)) break;
      } on FileSystemException {
        continue; // Just released.
      }
      if (!wait) return null;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  try {
    return await work();
  } finally {
    try {
      await lock.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
