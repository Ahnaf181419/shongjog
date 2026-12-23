import 'package:url_launcher/url_launcher.dart';

import '../../core/pending_sms_service.dart';
import '../contacts/contact_model.dart';
import '../contacts/contacts_repository.dart';
import '../household/household_check_in.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';

/// Someone an emergency message goes to. [name] can be empty.
typedef Person = ({String name, String phone});

/// Emergency actions via the cellular voice channel (tel: and SmsManager).
/// Bangladesh emergency numbers.
class EmergencyActions {
  // National hotlines (verified against BTRC + government directories).
  static const police = '999';
  static const fire = '16163';
  static const ambulance = '999';
  static const disaster = '333';
  static const redCrescent = '966';
  static const healthHotline = '16263';

  /// Open the system dialer with [number] prefilled.
  static Future<bool> dial(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) return launchUrl(uri);
    return false;
  }

  /// Open the phone's SMS app at the conversation with [phone].
  static Future<bool> openMessages(String phone) async {
    try {
      return await launchUrl(Uri(scheme: 'sms', path: phone));
    } catch (_) {
      return false;
    }
  }

  /// Everyone who should hear "I'm safe" or "I'm in danger": household
  /// members with a phone, then saved contacts. Reading them must never hold
  /// up a message, so a slow or broken store counts as empty.
  static Future<List<Person>> family() async => (await readFamily()).people;

  /// The same, and whether all of it could be read in time.
  static Future<({List<Person> people, bool complete})> readFamily(
      {Duration within = const Duration(seconds: 2)}) async {
    Future<T?> quick<T>(Future<T?> f) =>
        f.timeout(within).then<T?>((v) => v, onError: (_) => null);
    final (household, contacts) = await (
      quick(HouseholdStore.tryLoad()),
      quick<List<Contact>>(ContactsRepository.loadCustom()),
    ).wait;
    final members = household?.members ?? const <HouseholdMember>[];
    final saved = contacts ?? const <Contact>[];
    final names = {
      for (final c in saved) c.phone.trim(): c.nameBn.trim(),
      for (final m in members) m.phone?.trim(): m.name.trim(),
    };
    // Some people save 999 as a contact. It is not family. One number written
    // two ways is still one person, and one message to pay for.
    final seen = {police};
    return (
      people: [
        for (final phone in checkInPhones(members, saved))
          if (seen.add(phoneKey(phone)))
            (name: names[phone] ?? '', phone: phone),
      ],
      complete: household != null && contacts != null,
    );
  }

  static Future<List<String>> familyPhones() async =>
      [for (final p in await family()) p.phone];

  /// SOS by SMS: 999 first, then the family.
  ///
  /// We found no public confirmation that 999 reads SMS; every source
  /// describes a voice line. So the family always gets it too, and callers
  /// must keep telling the user to CALL 999.
  static Future<SmsReport> sendSos(String body,
          {String? reportId, List<String>? family}) async =>
      pendingSmsService.sendNow(
        body,
        {police, ...family ?? await familyPhones()}.toList(),
        reportId: reportId ?? 'sos-${DateTime.now().microsecondsSinceEpoch}',
      );
}
