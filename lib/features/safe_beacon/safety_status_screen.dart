import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../emergency/sos_session_screen.dart' show endSosFirst;
import '../emergency/emergency_actions.dart';
import '../emergency/sms_feedback.dart';
import '../emergency/sos_sms_template.dart';
import '../mesh_comm/mesh_service.dart';
import '../privacy/online_choice.dart';
import '../privacy/online_choice_screen.dart';
import 'safety_status_service.dart';
import '../../core/pending_sms_service.dart';
import '../../core/quick_location.dart';
import '../../app/theme.dart';
import '../../core/firebase_auth_service.dart';

/// "I'm Safe" / "I'm in Danger" status screen.
///
/// Two big buttons:
/// - **Safe** (green): broadcasts a safe status, queues SMS to contacts.
/// - **Danger** (red): asks the user to pick a danger type, grabs GPS
///   automatically, broadcasts a danger status with location, and
///   queues SMS. The admin's dashboard shows the danger count + GPS.
class SafetyStatusScreen extends StatefulWidget {
  const SafetyStatusScreen({super.key});

  @override
  State<SafetyStatusScreen> createState() => _SafetyStatusScreenState();
}

class _SafetyStatusScreenState extends State<SafetyStatusScreen> {
  bool _sending = false;

  // The queue is owned by [pendingSmsService] for the app's lifetime, not by
  // this screen. It used to be created here in initState() with the
  // connectivity listener torn down in dispose(), so the "will be notified
  // when the connection returns" promise only held while this screen stayed
  // mounted — navigating away silently dropped every queued emergency SMS.

  Future<({String name, String phone, String userId})> _readProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      // Empty when unset. A stand-in such as "User" would go into the SMS as
      // if it were a name.
      name: prefs.getString('user_name')?.trim() ?? '',
      phone: prefs.getString('user_phone') ?? '',
      userId: await stableUserId(prefs),
    );
  }

  // ── SAFE button ──────────────────────────────────────────────

  Future<void> _sendSafe() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      if (!await endSosFirst(context) || !mounted) return;
      final p = await _readProfile();

      // Audit F3 (2026-09-08): the safe beacon used to ship WITHOUT GPS
      // (null, null) — ported from the orphaned SafeBeaconScreen, whose
      // one-tap flow always tried a fix first. A safe message with a
      // location answers the family's real question ("WHERE are you
      // safe?") and fails soft when GPS is denied or times out.
      final gps = await quickLocation();
      if (!mounted) return;

      final report = SafetyReport(
        id: 'safe-${DateTime.now().microsecondsSinceEpoch}',
        userId: p.userId,
        userName: p.name.isEmpty ? null : p.name,
        userPhone: p.phone,
        status: SafetyReport.safeStatus,
        lat: gps?.lat,
        lon: gps?.lon,
        timestamp: DateTime.now(),
      );

      // 1. Record locally + broadcast over mesh.
      safetyStatusService.setMyReport(report);
      meshService.ensureRelayEngine();
      // jsonEncode, NOT '${report.toJson()}'. Interpolating the map calls
      // Map.toString(), which emits `{id: safe-1, …}` — not JSON — so every
      // receiver's jsonDecode threw and mesh safety relay silently did
      // nothing. See SafetyStatusService.ingestJson.
      meshService.sendMessage('SAFE:${jsonEncode(report.toJson())}',
          echoSelf: false);

      // 2. SMS to family and contacts (with GPS when available).
      final sms = await _sendSms(report.id,
          safeSmsBody(p.name, p.phone, gps?.lat, gps?.lon));

      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // Count-aware feedback, ported from SafeBeaconScreen: the
            // user must know whether contacts were notified now, will
            // be notified on reconnect, or there are none configured.
            content: Text(smsFeedback(l10n, sms)),
            // Green reads as "they know", so only when somebody does.
            backgroundColor: sms.sent > 0
                ? ShongjogTheme.toneFill(context, SemanticTone.success)
                : null,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ── DANGER button ────────────────────────────────────────────

  Future<void> _sendDanger() async {
    if (_sending) return;

    // 1. Ask the user to pick a danger type.
    final dangerType = await showModalBottomSheet<DangerType>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _DangerTypePicker(),
    );
    if (dangerType == null) return; // cancelled
    if (!mounted) return;

    final l10n = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      final p = await _readProfile();

      // 2. Auto-grab GPS (critical for danger reports).
      final gps = await quickLocation();

      final report = SafetyReport(
        id: 'danger-${DateTime.now().microsecondsSinceEpoch}',
        userId: p.userId,
        userName: p.name.isEmpty ? null : p.name,
        userPhone: p.phone,
        status: SafetyReport.dangerStatus,
        dangerType: dangerType,
        lat: gps?.lat,
        lon: gps?.lon,
        timestamp: DateTime.now(),
      );

      // 3. Record locally + broadcast over mesh.
      safetyStatusService.setMyReport(report);
      meshService.ensureRelayEngine();
      // jsonEncode — see the note on the SAFE: send above.
      meshService.sendMessage('DANGER:${jsonEncode(report.toJson())}',
          echoSelf: false);

      // 4. SMS to family and contacts (with GPS link).
      final sms = await _sendSms(
          report.id,
          dangerSmsBody(
              p.name, p.phone, dangerType.labelBn, gps?.lat, gps?.lon));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(smsFeedback(l10n, sms)),
            backgroundColor:
                ShongjogTheme.toneFill(context, SemanticTone.danger),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<SmsReport> _sendSms(String reportId, String body) async =>
      pendingSmsService.sendNow(body, await EmergencyActions.familyPhones(),
          reportId: reportId);

  // ── Build ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.safetyStatusTitle)),
      body: SafeArea(
        // Scrolls when it does not fit: large text or a small phone.
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
            children: [
              const SizedBox(height: 8),
              Icon(Icons.shield_rounded, size: 64, color: cs.primary),
              const SizedBox(height: 12),
              Text(
                l10n.safetyStatusDesc,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: cs.onSurfaceVariant),
              ),
              const Spacer(),

              // — DANGER button (red, top priority) —
              SizedBox(
                width: double.infinity,
                // main_shell pattern (audit F13): the label names the
                // action AND where it leads (the danger-type picker).
                // The inner button keeps handling sighted taps.
                child: Semantics(
                  button: true,
                  enabled: !_sending,
                  label: '${l10n.safetyDangerButton} — ${l10n.dangerTypePickerSubtitle}',
                  onTap: _sending ? null : _sendDanger,
                  child: ExcludeSemantics(
                    child: FilledButton.icon(
                      onPressed: _sending ? null : _sendDanger,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            ShongjogTheme.toneFill(context, SemanticTone.danger),
                        foregroundColor:
                            ShongjogTheme.onToneFill(context, SemanticTone.danger),
                        minimumSize: const Size.fromHeight(120),
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ShongjogTheme.radiusLg)),
                        textStyle: ShongjogTheme.buttonText(22),
                      ),
                      icon: _sending
                          ? SizedBox(
                              height: 24, width: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: ShongjogTheme.onToneFill(
                                      context, SemanticTone.danger)))
                          : const Icon(Icons.warning_rounded, size: 32),
                      label: Text(l10n.safetyDangerButton),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // — SAFE button (green) —
              SizedBox(
                width: double.infinity,
                child: Semantics(
                  button: true,
                  enabled: !_sending,
                  label: '${l10n.safetySafeButton} — ${l10n.safetyStatusDesc}',
                  onTap: _sending ? null : _sendSafe,
                  child: ExcludeSemantics(
                    child: FilledButton.icon(
                      onPressed: _sending ? null : _sendSafe,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            ShongjogTheme.toneFill(context, SemanticTone.success),
                        foregroundColor:
                            ShongjogTheme.onToneFill(context, SemanticTone.success),
                        minimumSize: const Size.fromHeight(120),
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ShongjogTheme.radiusLg)),
                        textStyle: ShongjogTheme.buttonText(22),
                      ),
                      icon: _sending
                          ? SizedBox(
                              height: 24, width: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: ShongjogTheme.onToneFill(
                                      context, SemanticTone.success)))
                          : const Icon(Icons.check_circle_rounded, size: 32),
                      label: Text(l10n.safetySafeButton),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),
              // Current status indicator. A live region so a screen
              // reader announces the new status when a report is sent.
              ListenableBuilder(
                listenable: safetyStatusService,
                builder: (context, _) {
                  final my = safetyStatusService.myReport;
                  if (my == null) {
                    return Semantics(
                      liveRegion: true,
                      child: Text(l10n.safetyStatusNone,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 14)),
                    );
                  }
                  return Semantics(
                    liveRegion: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          my.isDanger
                              ? Icons.warning_rounded
                              : Icons.check_circle_rounded,
                          size: 16,
                          color: ShongjogTheme.toneInk(context,
                              my.isDanger ? SemanticTone.danger : SemanticTone.success),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                          my.isDanger
                              ? '${l10n.safetyCurrentDanger}: ${my.dangerType?.label(l10n) ?? ''}'
                              : l10n.safetyCurrentSafe,
                          style: TextStyle(
                              color: ShongjogTheme.toneInk(context,
                                  my.isDanger ? SemanticTone.danger : SemanticTone.success),
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const _CoordinatorsOff(),
              const SizedBox(height: 24),
            ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Says that relief coordinators are not told, when that was switched off.
class _CoordinatorsOff extends StatefulWidget {
  const _CoordinatorsOff();

  @override
  State<_CoordinatorsOff> createState() => _CoordinatorsOffState();
}

class _CoordinatorsOffState extends State<_CoordinatorsOff> {
  late Future<({bool? coordinators, bool? ai})> _choice = OnlineChoice.read();

  Future<void> _change() async {
    await openOnlineChoice(context);
    if (mounted) setState(() => _choice = OnlineChoice.read());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _choice,
        builder: (context, snapshot) => snapshot.data?.coordinators != false
            ? const SizedBox.shrink()
            : TextButton(
                onPressed: _change,
                child: Text(AppLocalizations.of(context).trustDangerOff,
                    textAlign: TextAlign.center),
              ),
      );
}

// ── Danger-type bottom-sheet picker ─────────────────────────────

class _DangerTypePicker extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dangerTypePickerTitle,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface)),
          const SizedBox(height: 4),
          Text(l10n.dangerTypePickerSubtitle,
              style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final dt in DangerType.values)
                ActionChip(
                  label: Text(dt.label(l10n),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500)),
                  avatar: Icon(_iconFor(dt), size: 18, color: cs.error),
                  onPressed: () => Navigator.of(context).pop(dt),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(DangerType dt) => switch (dt) {
        DangerType.flood => Icons.water_drop_rounded,
        DangerType.fire => Icons.local_fire_department_rounded,
        DangerType.earthquake => Icons.vibration_rounded,
        DangerType.cyclone => Icons.cyclone_rounded,
        DangerType.landslide => Icons.landscape_rounded,
        DangerType.trapped => Icons.do_not_step_rounded,
        DangerType.medical => Icons.medical_services_rounded,
        DangerType.violence => Icons.gavel_rounded,
        DangerType.other => Icons.help_outline_rounded,
      };
}
