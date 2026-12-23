import '../../core/bangla_numerals.dart';
import '../../core/pending_sms_service.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_check_in.dart';

/// What to tell the user after messaging family. Says "sent" only for
/// messages the radio confirmed.
String smsFeedback(AppLocalizations l10n, SmsReport r) {
  if (r.handedOff) return l10n.smsHandedOff;
  String n(int v) => numberForLocale(v, l10n.localeName);
  return switch (checkInOutcome(sent: r.sent, pending: r.pending)) {
    CheckInOutcome.noRecipients => l10n.safetyNoContacts,
    CheckInOutcome.queued => l10n.willNotifyOnReconnect(n(r.pending)),
    CheckInOutcome.sent => r.pending == 0
        ? l10n.householdCheckInSent(n(r.sent))
        : l10n.dangerSmsSummary(n(r.sent), n(r.pending)),
  };
}

/// What to tell the user after an SOS. Never claims 999 has it: only that a
/// message left the phone, and always to call.
String sosFeedback(AppLocalizations l10n, SmsReport r) {
  if (r.handedOff) return l10n.smsHandedOff;
  if (r.sent == 0) return l10n.sosSendFailed;
  return l10n.sosSentOk(numberForLocale(r.sent, l10n.localeName));
}
