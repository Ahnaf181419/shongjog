import 'package:url_launcher/url_launcher.dart';

import '../../core/pending_sms_service.dart';
import '../contacts/contact_model.dart';
import '../contacts/contacts_repository.dart';
import '../household/household_check_in.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';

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

  /// Everyone who should hear "I'm safe" or "I'm in danger": household
  /// members with a phone, then saved contacts. Reading them must never hold
  /// up a message, so a slow or broken store counts as empty.
  static Future<List<String>> familyPhones() async {
    Future<T> quick<T>(Future<T> f, T fallback) =>
        f.timeout(const Duration(seconds: 2)).catchError((_) => fallback);
    final (household, contacts) = await (
      quick(HouseholdStore.load(), const HouseholdProfile()),
      quick(ContactsRepository.loadCustom(), const <Contact>[]),
    ).wait;
    return checkInPhones(household.members, contacts);
  }

  /// SOS by SMS: 999 first, then the family.
  ///
  /// We found no public confirmation that 999 reads SMS; every source
  /// describes a voice line. So the family always gets it too, and callers
  /// must keep telling the user to CALL 999.
  static Future<SmsReport> sendSos(String body) async =>
      pendingSmsService.sendNow(
        body,
        {police, ...await familyPhones()}.toList(),
        reportId: 'sos-${DateTime.now().microsecondsSinceEpoch}',
      );
}
