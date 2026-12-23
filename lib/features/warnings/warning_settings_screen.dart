import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import 'warning_check.dart';

/// Phones that each hide background permission somewhere else.
enum PhoneBrand {
  xiaomi('Xiaomi, Redmi, Poco'),
  vivo('Vivo, iQOO'),
  oppo('Oppo, Realme, OnePlus'),
  samsung('Samsung'),
  other('');

  const PhoneBrand(this.label);

  final String label;

  static PhoneBrand of(String maker) {
    final m = maker.toLowerCase();
    bool any(List<String> names) => names.any(m.contains);
    if (any(['xiaomi', 'redmi', 'poco'])) return xiaomi;
    if (any(['vivo', 'iqoo'])) return vivo;
    if (any(['oppo', 'realme', 'oneplus'])) return oppo;
    if (any(['samsung'])) return samsung;
    return other;
  }

  String steps(AppLocalizations l10n) => switch (this) {
        xiaomi => l10n.warnNotifyStepsXiaomi,
        vivo => l10n.warnNotifyStepsVivo,
        oppo => l10n.warnNotifyStepsOppo,
        samsung => l10n.warnNotifyStepsSamsung,
        other => l10n.warnNotifyStepsOther,
      };

  String name(AppLocalizations l10n) =>
      this == other ? l10n.warnNotifyBrandOther : label;
}

/// Whether warnings can reach this phone, and how to help them through.
class WarningSettingsScreen extends StatefulWidget {
  const WarningSettingsScreen({super.key});

  @override
  State<WarningSettingsScreen> createState() => _WarningSettingsScreenState();
}

class _WarningSettingsScreenState extends State<WarningSettingsScreen>
    with WidgetsBindingObserver {
  DateTime? _checked;

  /// Null until the phone has answered.
  bool? _allowed;
  bool _speak = true;
  PhoneBrand _brand = PhoneBrand.other;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _findBrand();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings, where the answer may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    // The background check writes from its own isolate.
    await prefs.reload();
    final at = prefs.getInt(lastAnswerKey);
    if (!mounted) return;
    setState(() {
      _checked = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
      _speak = prefs.getBool(speakDangerKey) ?? true;
    });
    try {
      final allowed = await Permission.notification.isGranted;
      if (mounted) setState(() => _allowed = allowed);
    } catch (e) {
      debugPrint('[Warnings] permission unknown: $e');
    }
  }

  Future<void> _findBrand() async {
    try {
      final phone = await DeviceInfoPlugin().androidInfo;
      final brand = PhoneBrand.of('${phone.manufacturer} ${phone.brand}');
      if (mounted) setState(() => _brand = brand);
    } catch (e) {
      debugPrint('[Warnings] phone brand unknown: $e');
    }
  }

  /// Ask [permission]; where Android will not, open the app's settings page.
  Future<void> _ask(Permission permission) async {
    try {
      if (!await permission.request().isGranted) await openAppSettings();
    } catch (e) {
      debugPrint('[Warnings] could not ask: $e');
    }
    await _load();
  }

  Future<void> _setSpeak(bool on) async {
    setState(() => _speak = on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(speakDangerKey, on);
  }

  Future<void> _test({required bool loud}) async {
    final l10n = AppLocalizations.of(context);
    final shown = await sendTestWarning(l10n, loud: loud);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(
              shown ? l10n.warnNotifyTestSent : l10n.warnNotifyTestFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final checked = _checked;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.warnNotifyTitle)),
      body: AppList(children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Fact(
                icon: Icons.schedule_rounded,
                // Four missed checks in a row: something holds them back.
                tone: checked == null ||
                        DateTime.now().difference(checked).inHours >= 1
                    ? SemanticTone.warning
                    : SemanticTone.success,
                text: checked == null
                    ? l10n.warnNotifyNeverChecked
                    : '${l10n.warnNotifyLastCheck}: ${timeAgo(l10n, checked)}',
              ),
              if (_allowed case final allowed?) ...[
                const SizedBox(height: ShongjogTheme.space3),
                _Fact(
                  icon: allowed
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_rounded,
                  tone: allowed ? SemanticTone.success : SemanticTone.danger,
                  text: allowed
                      ? l10n.warnNotifyPermissionOn
                      : l10n.warnNotifyPermissionOff,
                ),
                if (!allowed) ...[
                  const SizedBox(height: ShongjogTheme.space3),
                  FilledButton(
                    onPressed: () => _ask(Permission.notification),
                    child: Text(l10n.warnNotifyPermissionFix,
                        textAlign: TextAlign.center),
                  ),
                ],
              ],
            ],
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              title: Text(l10n.warnNotifySpeak),
              subtitle: Text(l10n.warnNotifySpeakDesc),
              value: _speak,
              onChanged: _setSpeak,
            ),
          ),
        ),
        Text(l10n.warnNotifyHonest, style: text.bodyMedium),
        SectionLabel(l10n.warnNotifyTestSection),
        FilledButton.icon(
          onPressed: () => _test(loud: false),
          icon: const Icon(Icons.notifications_rounded),
          label: Text(l10n.warnNotifyTestSend, textAlign: TextAlign.center),
        ),
        OutlinedButton.icon(
          onPressed: () => _test(loud: true),
          icon: const Icon(Icons.volume_up_rounded),
          label: Text(l10n.warnNotifyTestLoud, textAlign: TextAlign.center),
        ),
        SectionLabel(l10n.warnNotifyKeepSection),
        Text(l10n.warnNotifyKeepDesc, style: text.bodyMedium),
        AppCard(child: _Steps(_brand)),
        FilledButton(
          onPressed: openAppSettings,
          child: Text(l10n.warnNotifyOpenApp, textAlign: TextAlign.center),
        ),
        OutlinedButton(
          onPressed: () => _ask(Permission.ignoreBatteryOptimizations),
          child: Text(l10n.warnNotifyOpenBattery, textAlign: TextAlign.center),
        ),
        SectionLabel(l10n.warnNotifyOtherPhones),
        for (final b in PhoneBrand.values)
          if (b != _brand) AppCard(child: _Steps(b)),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.tone, required this.text});

  final IconData icon;
  final SemanticTone tone;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, color: ShongjogTheme.toneInk(context, tone)),
          const SizedBox(width: ShongjogTheme.space3),
          Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
        ],
      );
}

/// Numbered steps for one brand of phone.
class _Steps extends StatelessWidget {
  const _Steps(this.brand);

  final PhoneBrand brand;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final steps = brand.steps(l10n).split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(brand.name(l10n), style: text.titleMedium),
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(top: ShongjogTheme.space2),
            child: Text('${numberForLocale(i + 1, l10n.localeName)}. $step',
                style: text.bodyMedium),
          ),
      ],
    );
  }
}
