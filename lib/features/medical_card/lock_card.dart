import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/bangla_numerals.dart';
import '../../core/local_notification_service.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';

enum LockCardField { age, blood, notes }

/// Whose details show on the locked screen, and which. Only names are saved
/// here; the details are read from the household each time.
class LockCardChoice {
  const LockCardChoice(
      {required this.person, required this.fields, this.callName});

  /// [idOf] the person, as names can repeat. The same for [callName].
  final String person;
  final Set<LockCardField> fields;

  /// The family member whose number is on the card.
  final String? callName;

  static String idOf(HouseholdMember m) =>
      [m.name, m.relation, m.phone?.trim() ?? ''].join('|');

  static HouseholdMember? find(List<HouseholdMember> members, String? who) {
    if (who == null) return null;
    final same = members.where((m) => idOf(m) == who);
    if (same.isNotEmpty) return same.first;
    final named = members.where((m) => m.name == who).toList();
    return named.length == 1 ? named.single : null;
  }

  /// The same people after an edit turned the list [before] into [after].
  /// Itself when nothing has to change.
  LockCardChoice follow(
      List<HouseholdMember> before, List<HouseholdMember> after) {
    if (before.length != after.length) return this;
    String? moved(String? who) {
      final old = find(before, who);
      if (old == null || find(after, who) != null) return who;
      final now = after[before.indexOf(old)];
      final phone = old.phone?.trim() ?? '';
      // One edit at a time: the name or the number is still the same, or the
      // others are. Never show somebody else's details.
      final others = before.length - 1;
      final kept = [
        for (var i = 0; i < before.length; i++)
          if (idOf(before[i]) == idOf(after[i])) i,
      ].length;
      return kept == others ||
              now.name == old.name ||
              (phone.isNotEmpty && phone == now.phone?.trim())
          ? idOf(now)
          : who;
    }

    final (p, c) = (moved(person)!, moved(callName));
    return p == person && c == callName
        ? this
        : LockCardChoice(person: p, fields: fields, callName: c);
  }

  String encode() => jsonEncode({
        'person': person,
        'fields': [for (final f in fields) f.name],
        'call': callName,
      });

  static LockCardChoice? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return LockCardChoice(
        person: j['person'] as String,
        fields: {
          for (final f in j['fields'] as List)
            LockCardField.values.byName(f as String),
        },
        callName: j['call'] as String?,
      );
    } catch (_) {
      return null; // Unreadable means off: better than showing too much.
    }
  }
}

/// The medical card on the locked screen: a silent notification anybody
/// holding the phone can read. Off until the person turns it on.
abstract final class LockCard {
  static const prefKey = 'pref_lock_card';
  static const notificationId = 999002;

  @visibleForTesting
  static Future<bool> Function(String? title, String? body)? debugShow;

  static Future<LockCardChoice?> choice() async => LockCardChoice.decode(
      (await SharedPreferences.getInstance()).getString(prefKey));

  /// Call at every launch: Android drops the notification on a restart. Also
  /// follows later changes to the household.
  static Future<void> start() async {
    HouseholdStore.changes.removeListener(_changed);
    HouseholdStore.changes.addListener(_changed);
    await refresh();
  }

  static void _changed() => unawaited(refresh(saved: true));

  /// Turn on with [choice], or off with null. False when the phone did not
  /// show the card, such as with notifications turned off. The choice is then
  /// not kept, so the switch never claims what is not true.
  static Future<bool> set(LockCardChoice? choice) async {
    final prefs = await SharedPreferences.getInstance();
    if (choice == null) {
      await prefs.remove(prefKey);
      await _show(null, null);
      return true;
    }
    await prefs.setString(prefKey, choice.encode());
    if (await refresh()) return true;
    await prefs.remove(prefKey);
    await _show(null, null);
    return false;
  }

  /// Draw the card again from what is saved. True when it is showing. [saved]
  /// says that the household was just saved, so an empty one is really empty.
  static Future<bool> refresh({bool saved = false}) async {
    var chosen = await choice();
    if (chosen == null) return false;
    final household = await HouseholdStore.load();
    // Otherwise it can also be a store that cannot be read. Leave the card.
    if (household.isEmpty && !saved) return false;
    final now = chosen.follow(_members, household.members);
    _members = household.members;
    if (!identical(now, chosen)) {
      chosen = now;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, now.encode());
    }
    final l10n = lookupAppLocalizations(localeController.locale);
    final text = lockCardText(l10n, chosen, household.members);
    await _show(text?.$1, text?.$2);
    return text != null && _lastShown;
  }

  static bool _lastShown = false;

  /// The household as last seen, to follow a person whose name was corrected.
  static List<HouseholdMember> _members = const [];

  /// Null takes the card down.
  static Future<void> _show(String? title, String? body) async {
    final fake = debugShow;
    if (fake != null) {
      _lastShown = await fake(title, body);
    } else if (title == null || body == null) {
      _lastShown = false;
      try {
        await FlutterLocalNotificationsPlugin().cancel(id: notificationId);
      } catch (e) {
        debugPrint('[LockCard] not removed: ${e.runtimeType}');
      }
    } else {
      final l10n = lookupAppLocalizations(localeController.locale);
      _lastShown = await localNotificationService.showPinned(
        id: notificationId,
        channelName: l10n.medicalCardTitle,
        channelDescription: l10n.pairLockTitle,
        title: title,
        body: body,
      );
    }
  }
}

/// Title and text of the card, or null when that person is not in the
/// household any more or nothing is left to show.
(String, String)? lockCardText(AppLocalizations l10n, LockCardChoice choice,
    List<HouseholdMember> members) {
  final m = LockCardChoice.find(members, choice.person);
  if (m == null) return null;
  final call = LockCardChoice.find(members, choice.callName);
  String line(String label, String value) => '$label: $value';
  final blood = m.bloodGroup?.trim() ?? '', notes = m.medicalNotes?.trim() ?? '';
  final lines = [
    if (choice.fields.contains(LockCardField.blood) && blood.isNotEmpty)
      line(l10n.medicalCardBloodGroup, blood),
    if (choice.fields.contains(LockCardField.notes) && notes.isNotEmpty)
      line(l10n.householdMemberMedicalNotes, notes),
    if (choice.fields.contains(LockCardField.age) && m.age != null)
      line(l10n.householdMemberAge, numberForLocale(m.age!, l10n.localeName)),
    if (call?.phone?.trim() case final phone? when phone.isNotEmpty)
      line(l10n.medicalCardEmergencyContact, '${call!.name}, $phone'),
  ];
  if (lines.isEmpty) return null;
  return ('${l10n.medicalCardTitle}: ${m.name}', lines.join('\n'));
}

extension PinnedNotification on LocalNotificationService {
  /// A silent notification that stays, and that a locked phone shows in full.
  /// False when the phone did not take it.
  Future<bool> showPinned({
    required int id,
    required String channelName,
    required String channelDescription,
    required String title,
    required String body,
  }) async {
    try {
      await initialize();
      final android = FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return false;
      if (await android.areNotificationsEnabled() == false) return false;
      await android.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: AndroidNotificationDetails(
          'shongjog_lock_card',
          channelName,
          channelDescription: channelDescription,
          // Not low: Android keeps those off the locked screen by default. It
          // makes no sound because the channel has none.
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: false,
          enableVibration: false,
          icon: LocalNotificationService.smallIcon,
          color: LocalNotificationService.accent,
          visibility: NotificationVisibility.public,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showWhen: false,
          styleInformation: BigTextStyleInformation(body),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('LocalNotificationService: showPinned failed: $e');
      return false;
    }
  }
}
