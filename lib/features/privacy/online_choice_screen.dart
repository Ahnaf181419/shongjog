import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/device_registry_service.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_store.dart';
import '../my_data/tile_card.dart';
import 'online_choice.dart';

/// Whether photos may go to the online AI. Shows the choice if not. Only for a
/// tool the person opened in peace, never on the way to help.
Future<bool> askBeforeAi(BuildContext context) async {
  if (await OnlineChoice.mayUseAi()) return true;
  if (!context.mounted) return false;
  await openOnlineChoice(context);
  return OnlineChoice.mayUseAi();
}

Future<void> openOnlineChoice(BuildContext context) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => const OnlineChoiceScreen()));

/// What may go online, each with a switch that is off until the person turns
/// it on. The same page asks the first time and changes it later. Going back
/// without saving answers nothing.
class OnlineChoiceScreen extends StatefulWidget {
  const OnlineChoiceScreen({super.key});

  @override
  State<OnlineChoiceScreen> createState() => _OnlineChoiceScreenState();
}

class _OnlineChoiceScreenState extends State<OnlineChoiceScreen> {
  bool _loaded = false;
  bool? _savedCoordinators;
  bool _coordinators = false;
  bool _ai = false;
  bool _household = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final now = await OnlineChoice.read();
      final prefs = await SharedPreferences.getInstance();
      _savedCoordinators = now.coordinators;
      _coordinators = now.coordinators ?? false;
      _ai = now.ai ?? false;
      _household = prefs.getBool(HouseholdStore.prefCloudHousehold) ?? false;
    } catch (_) {
      // Shown as off, which is also how the app treats it.
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await OnlineChoice.save(coordinators: _coordinators, ai: _ai);
      await (await SharedPreferences.getInstance())
          .setBool(HouseholdStore.prefCloudHousehold, _ai && _household);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.trustSaveFailed)));
      return;
    }
    if (_coordinators != _savedCoordinators) {
      // Not awaited: offline these answer only when the internet is back.
      unawaited(_coordinators
          ? deviceRegistryService.registerSelf()
          : deviceRegistryService.removeName());
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.trustSaved)));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    Widget more(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(ShongjogTheme.space4, 0,
              ShongjogTheme.space4, ShongjogTheme.space4),
          child: Text(s, style: text.bodyMedium),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trustOnlineTitle)),
      body: !_loaded
          ? const SizedBox.shrink()
          : AppList(children: [
              Text(l10n.trustOnlineIntro, style: text.bodyMedium),
              TileCard(children: [
                SwitchListTile(
                  title: Text(l10n.trustCoordTitle, style: text.titleMedium),
                  subtitle: Text(l10n.trustCoordDesc, style: text.bodyMedium),
                  value: _coordinators,
                  onChanged: (v) => setState(() => _coordinators = v),
                ),
                more(_savedCoordinators == null
                    ? '${l10n.trustCoordOff} ${l10n.trustCoordUnasked}'
                    : l10n.trustCoordOff),
              ]),
              TileCard(children: [
                SwitchListTile(
                  title: Text(l10n.trustAiTitle, style: text.titleMedium),
                  subtitle: Text(l10n.trustAiDesc, style: text.bodyMedium),
                  value: _ai,
                  onChanged: (v) => setState(() => _ai = v),
                ),
                more(l10n.trustAiOff),
                if (_ai)
                  SwitchListTile(
                    title: Text(l10n.privacyCloudHousehold,
                        style: text.titleMedium),
                    subtitle: Text(l10n.privacyCloudHouseholdDesc,
                        style: text.bodyMedium),
                    value: _household,
                    onChanged: (v) => setState(() => _household = v),
                  ),
              ]),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.trustSave),
              ),
              SectionLabel(l10n.trustAlways),
              AppCard(
                  child: Text(l10n.trustAlwaysList, style: text.bodyMedium)),
            ]),
    );
  }
}

/// Asks on Home, without standing in front of anything, until it is answered.
class OnlineChoiceCard extends StatefulWidget {
  const OnlineChoiceCard({super.key});

  @override
  State<OnlineChoiceCard> createState() => _OnlineChoiceCardState();
}

class _OnlineChoiceCardState extends State<OnlineChoiceCard> {
  bool _ask = false;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    try {
      final now = await OnlineChoice.read();
      if (!mounted) return;
      setState(() => _ask = now.coordinators == null || now.ai == null);
    } catch (_) {
      // Unread means off everywhere; ask another time.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ask) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ShongjogTheme.space3),
      child: ActionTile(
        icon: Icons.privacy_tip_rounded,
        title: l10n.trustAskTitle,
        subtitle: l10n.trustAskDesc,
        onTap: () async {
          await openOnlineChoice(context);
          await _look();
        },
      ),
    );
  }
}
