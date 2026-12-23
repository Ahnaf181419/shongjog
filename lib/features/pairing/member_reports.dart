import 'dart:convert';

import '../household/household_models.dart';
import '../household/household_store.dart';
import '../safe_beacon/safety_status_service.dart';
import 'identity.dart';
import 'pair_link.dart' show phoneTail;

/// What the reports say about one family member.
///
/// [proven]: the newest report signed by the key saved for them.
/// [claimed]: a newer one that only uses their name or number. Anybody can
/// send that, so show it as "says", never as a fact.
typedef MemberNews = ({SafetyReport? proven, SafetyReport? claimed});

/// [reports] is `safetyStatusService.everyReport`.
MemberNews newsAbout(HouseholdMember m, Iterable<SafetyReport> reports) {
  SafetyReport? newest(Iterable<SafetyReport> rs) => rs.fold(null,
      (best, r) => best == null || r.timestamp.isAfter(best.timestamp) ? r : best);

  final key = m.publicKey;
  bool own(SafetyReport r) => key != null && r.signedBy == key;
  final proven = newest(reports.where(own));

  final name = m.name.trim(), phone = phoneTail(m.phone);
  final claims = reports.where((r) =>
      !own(r) &&
      ((name.isNotEmpty && r.userName?.trim() == name) ||
          (phone.length >= 10 && phoneTail(r.userPhone) == phone)) &&
      (proven == null || r.timestamp.isAfter(proven.timestamp)));
  // A possible call for help comes before a possible "I'm safe".
  return (
    proven: proven,
    claimed: newest(claims.where((r) => r.isDanger)) ?? newest(claims),
  );
}

/// When each member's own phone last said they are safe, by name.
Map<String, DateTime> provenCheckIns(
        List<HouseholdMember> members, Iterable<SafetyReport> reports) =>
    _safeTimes(members, (m) => newsAbout(m, reports).proven);

/// When somebody using their name or number last said so.
Map<String, DateTime> claimedCheckIns(
        List<HouseholdMember> members, Iterable<SafetyReport> reports) =>
    _safeTimes(members, (m) => newsAbout(m, reports).claimed);

Map<String, DateTime> _safeTimes(List<HouseholdMember> members,
        SafetyReport? Function(HouseholdMember) pick) =>
    {
      for (final m in members)
        if (pick(m) case final r? when r.isSafe && m.name.trim().isNotEmpty)
          m.name.trim(): r.timestamp,
    };

/// A `SAFE:`/`DANGER:` message, and the family member whose phone signed it.
/// Null for chat text that only starts with those words.
Future<({SafetyReport report, HouseholdMember? member})?> readReport(
    String text) async {
  final SafetyReport report;
  final String? signer;
  try {
    final m = jsonDecode(text.substring(text.indexOf(':') + 1))
        as Map<String, dynamic>;
    signer = m['sig'] == null ? null : await reportSigner(m);
    report = SafetyReport.fromJson(m, viaMesh: true, signedBy: signer);
  } catch (_) {
    return null;
  }
  if (signer == null) return (report: report, member: null);
  // A slow store must not hold up an alarm.
  final household = await HouseholdStore.load().timeout(
      const Duration(seconds: 2),
      onTimeout: () => HouseholdProfile.empty);
  return (
    report: report,
    member: household.members.where((m) => m.publicKey == signer).firstOrNull,
  );
}
