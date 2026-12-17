import '../contacts/contact_model.dart';
import '../safe_beacon/safety_status_service.dart';
import 'household_models.dart';

/// Pure decision logic for the Phase 2 household check-in (plan §2.2) —
/// the 2-tap "আমি ঠিক আছি" button on the household card.
///
/// Everything here is plain Dart so the queue behaviour (who receives an
/// SMS, which feedback branch fires, when a member's last check-in is
/// recorded) is unit-testable without a widget tree.
/// `household_card.dart` composes these with GPS, the mesh broadcast and
/// the persistent SMS queue.

/// Phone numbers one check-in SMS should reach: every household member
/// with a phone, then every saved emergency contact, de-duplicated.
/// Household first — they are the primary audience; the emergency
/// contacts are the safety net. A Dart set literal keeps insertion order.
List<String> checkInPhones(
    List<HouseholdMember> members, List<Contact> contacts) {
  final phones = <String>{};
  for (final m in members) {
    final p = m.phone?.trim() ?? '';
    if (p.isNotEmpty) phones.add(p);
  }
  for (final c in contacts) {
    final p = c.phone.trim();
    if (p.isNotEmpty) phones.add(p);
  }
  return phones.toList();
}

/// Report id for one check-in, mirroring the beacon's `safe-…` ids.
/// Passed to `PendingSmsService.enqueue` as `reportId`, which is what
/// gives the household check-in the queue's restart dedupe and 24h
/// expiry — exactly the protection the beacon's contact SMSs get.
String checkInReportId(DateTime now) =>
    'household-${now.microsecondsSinceEpoch}';

/// The delivery-dedupe key the SMS queue records: `reportId|phone`.
/// Pinned here so the household flow and `SmsQueue._markCompleted` can
/// never drift apart on the shape.
String checkInDedupeKey(String reportId, String phone) => '$reportId|$phone';

/// SMS body for the check-in — the same "আমি নিরাপদ" message the safety
/// beacon sends (mirrors the private `_safeMessage` in
/// `safety_status_screen.dart`). Hardcoded Bangla on purpose: it is SMS
/// payload for a Bangla-speaking recipient, not UI copy — identical to
/// the beacon precedent.
String checkInSmsBody(String name, String phone, double? lat, double? lon) {
  final loc = (lat != null && lon != null)
      ? 'অবস্থান: https://maps.google.com/?q=$lat,$lon'
      : '';
  return 'আমি নিরাপদ আছি। আমি $name। ফোন: $phone।$loc';
}

/// Which feedback the card shows after a check-in.
enum CheckInOutcome { sent, queued, noRecipients }

/// The feedback branch. `sent > 0` → "notified N"; messages still in the
/// queue (offline, or delivery failed) → "queued"; nobody configured to
/// reach at all → the explicit no-contacts branch instead of a misleading
/// "will notify 0" (independent-review suggestion 2, 2026-09-09 — same
/// reasoning the safety screen applies to its contact SMSs).
CheckInOutcome checkInOutcome({required int sent, required int pending}) {
  if (sent > 0) return CheckInOutcome.sent;
  if (pending > 0) return CheckInOutcome.queued;
  return CheckInOutcome.noRecipients;
}

/// Last check-in times implied by ingested safety reports: a household
/// member is "ঠিক আছে at T" when a SAFE report carrying their exact name
/// arrives (over the mesh relay, or Firestore for admin devices — the
/// same `safetyStatusService` feed both). Danger reports and names that
/// are not household members are ignored; several reports for one member
/// resolve to the latest timestamp.
///
/// Name-keyed on purpose: members have no stable id (the model's honest
/// handle is the list index, which reorders on edit) and a report only
/// carries the sender's display name.
/// shortcut: two members with the same name collapse into one line;
/// give members ids if that ever bites.
Map<String, DateTime> checkInsFromReports(
    List<HouseholdMember> members, Iterable<SafetyReport> reports) {
  final names = members
      .map((m) => m.name.trim())
      .where((n) => n.isNotEmpty)
      .toSet();
  final out = <String, DateTime>{};
  for (final r in reports) {
    if (!r.isSafe) continue;
    final name = r.userName?.trim();
    if (name == null || !names.contains(name)) continue;
    final existing = out[name];
    if (existing == null || r.timestamp.isAfter(existing)) {
      out[name] = r.timestamp;
    }
  }
  return out;
}

/// Merge check-in timestamps: an incoming time only overwrites a known
/// one when it is strictly newer, so a stale mesh report arriving late
/// can never move a member's "last safe" line backwards.
Map<String, DateTime> mergeCheckIns(
    Map<String, DateTime> known, Map<String, DateTime> incoming) {
  final merged = Map.of(known);
  incoming.forEach((name, at) {
    final existing = merged[name];
    if (existing == null || at.isAfter(existing)) merged[name] = at;
  });
  return merged;
}
