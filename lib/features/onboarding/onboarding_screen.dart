import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/locale_controller.dart';
import '../../features/voice/tts_service.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_check_in.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../places/places_store.dart';
import '../profile/districts_loader.dart';
import '../warnings/warning_check.dart';

/// First run, in under a minute and without internet: language, whose warnings
/// I want, whom to tell, what each permission is for, and one useful act.
///
/// Shown only when `pref_has_onboarded` is false. Every step can be skipped.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _personController = TextEditingController();
  final _phoneController = TextEditingController();
  final _tts = TtsService();
  int _page = 0;

  /// Voice guidance is OFF until the user taps "কথা বলুন". That tap IS
  /// the consent: after it, every page is read aloud as it appears, so
  /// a user who cannot read Bangla can follow the whole flow. Nothing
  /// is ever spoken before that (no auto-playing audio without consent).
  bool _voiceGuidance = false;

  static const _pages = 5;
  static const _tellPage = 2;

  /// The district chosen on the place page, as its canonical id.
  String? _districtId;

  /// The number already in the household, so that going back and forth does not
  /// add the same person twice.
  String? _savedPhone;
  bool _phoneBad = false;
  bool _busy = false;

  final Set<Permission> _granted = {};

  /// One permission per tap, next to the reason for it. Asking here, while
  /// the user is calm, is what lets an SOS leave without a system dialog.
  Future<void> _ask(Permission permission, {bool settings = true}) async {
    try {
      final status = await permission.request();
      if (status.isPermanentlyDenied && settings) await openAppSettings();
      if (mounted && status.isGranted) {
        setState(() => _granted.add(permission));
      }
    } catch (e) {
      debugPrint('[Onboarding] permission request failed: $e');
    }
  }

  /// The order they are shown and asked in: what this phone needs first to warn
  /// its owner, and then to call for help.
  static const _permissions = [
    Permission.notification,
    Permission.sms,
    Permission.locationWhenInUse,
    Permission.microphone,
  ];

  Future<void> _askAll() async {
    for (final p in _permissions) {
      if (!mounted) return;
      await _ask(p, settings: false);
    }
  }

  static (IconData, String, String) _why(Permission p, AppLocalizations l10n) {
    if (p == Permission.notification) {
      return (
        Icons.notifications_rounded,
        l10n.onboardingNotify,
        l10n.onboardingNotifyDesc
      );
    }
    if (p == Permission.sms) {
      return (Icons.sms_rounded, l10n.onboardingPhone, l10n.askPermSms);
    }
    if (p == Permission.locationWhenInUse) {
      return (
        Icons.location_on_rounded,
        l10n.onboardingGps,
        l10n.onboardingGpsDesc
      );
    }
    return (Icons.mic_rounded, l10n.onboardingMic, l10n.onboardingMicDesc);
  }

  /// The spoken text for [page] — title plus the lines that matter,
  /// built from the same l10n strings the page shows.
  String _pageSpeech(int page) {
    final l10n = AppLocalizations.of(context);
    switch (page) {
      case 0:
        return '${l10n.onboardingWelcome}. ${l10n.onboardingDesc}';
      case 1:
        return '${l10n.placePrompt}. ${l10n.placePromptDesc}';
      case _tellPage:
        return '${l10n.askTellTitle}. ${l10n.askTellDesc}';
      case 3:
        return [
          l10n.askPermTitle,
          for (final p in _permissions)
            if (_why(p, l10n) case (_, final title, final why)) '$title: $why',
          l10n.askPermHint,
        ].join('. ');
      default:
        return '${l10n.onboardingReady}. ${l10n.askFinishTry}';
    }
  }

  /// Read the current page aloud and turn voice guidance on for the rest
  /// of the flow. Fire-and-forget: a missing TTS engine must never block
  /// the onboarding.
  Future<void> _speakCurrentPage() async {
    _voiceGuidance = true;
    try {
      await _tts.speak(_pageSpeech(_page));
    } catch (e) {
      debugPrint('[Onboarding] TTS failed: $e');
    }
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', name);
    }
  }

  /// Replaces an earlier choice: this page is for one place, "my places" is for
  /// the rest.
  Future<void> _savePlace(String id) async {
    setState(() => _districtId = id);
    final l10n = AppLocalizations.of(context);
    try {
      final place = await PlacesStore.placeForDistrict(id);
      if (place == null || _districtId != id) return;
      await PlacesStore.save([place]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_district', id);
    } catch (e) {
      debugPrint('[Onboarding] place not saved: ${e.runtimeType}');
      if (!mounted) return;
      setState(() => _districtId = null);
      _tell(l10n.askNotSaved);
    }
  }

  /// False when what was typed cannot be used or stored. Nothing typed is fine.
  Future<bool> _savePerson() async {
    final name = _personController.text.trim();
    final phone = cleanPhone(_phoneController.text);
    if (name.isEmpty && _phoneController.text.trim().isEmpty) return true;
    final bad = phoneKey(phone).length < 10;
    setState(() => _phoneBad = bad);
    if (bad) return false;
    final l10n = AppLocalizations.of(context);
    final member = HouseholdMember(
        name: name.isEmpty ? phone : name,
        relation: l10n.askRelation,
        phone: phone);
    int find(List<HouseholdMember> all, String number) =>
        all.indexWhere((m) => phoneKey(m.phone ?? '') == phoneKey(number));
    final at = find((await HouseholdStore.load()).members, _savedPhone ?? phone);
    if (at < 0) {
      await HouseholdStore.addMember(member);
    } else {
      await HouseholdStore.updateMemberAt(at, member);
    }
    // The store does not say when it could not write.
    if (find((await HouseholdStore.load()).members, phone) < 0) {
      _tell(l10n.askNotSaved);
      return false;
    }
    _savedPhone = phone;
    return true;
  }

  void _tell(String words) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(words)));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _personController.dispose();
    _phoneController.dispose();
    _pageController.dispose();
    // Stop any in-flight speech — the flow is over.
    try {
      _tts.stop();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _next() async {
    // Saving takes a moment, and a second tap would skip a page.
    if (_busy) return;
    _busy = true;
    try {
      await _saveName();
      if (_page == _tellPage && !await _savePerson()) return;
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } finally {
      _busy = false;
    }
  }

  void _back() {
    if (_page > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Skipping must not lose what was typed, nor hold anyone here because of it.
  Future<void> _goToHome() async {
    await _saveName();
    if (_page == _tellPage) await _savePerson();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pref_has_onboarded', true);
    if (!mounted) return;
    widget.onComplete();
  }

  Future<void> _finishTo(String route) async {
    // Captured before the awaits: onComplete replaces this screen, and its
    // context with it (audit F12, 2026-09-08).
    final navigator = Navigator.of(context);
    await _goToHome();
    if (navigator.mounted) unawaited(navigator.pushNamed(route));
  }

  Future<void> _testWarning() async {
    final l10n = AppLocalizations.of(context);
    final shown = await sendTestWarning(l10n);
    _tell(shown ? l10n.warnNotifyTestSent : l10n.warnNotifyTestFailed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                // Only the buttons turn the page: they save what was typed.
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) {
                  setState(() => _page = i);
                  // Voice guidance continues once the user has opted in.
                  if (_voiceGuidance) _speakCurrentPage();
                },
                children: [
                  _welcomePage(),
                  _placePage(),
                  _personPage(),
                  _permissionsPage(),
                  _finishPage(),
                ],
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  /// One page: an icon, what it is about, one line why, and [children].
  Widget _step(
      IconData icon, String title, String why, List<Widget> children) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShongjogTheme.space5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShongjogTheme.space4,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.primary),
            Semantics(
              header: true,
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall),
            ),
            Text(why,
                textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _welcomePage() {
    final l10n = AppLocalizations.of(context);
    return _step(Icons.shield_rounded, l10n.onboardingWelcome,
        l10n.onboardingDesc, [
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'bn', label: Text(l10n.langBn)),
          ButtonSegment(value: 'en', label: Text(l10n.langEn)),
        ],
        selected: {localeController.languageCode},
        onSelectionChanged: (s) => localeController.setLocale(Locale(s.first)),
      ),
    ]);
  }

  late Future<Map<String, List<String>>> _districts;
  String? _districtsFor;

  Widget _placePage() {
    final l10n = AppLocalizations.of(context);
    if (_districtsFor != l10n.localeName) {
      _districtsFor = l10n.localeName;
      _districts = loadDistricts(l10n.localeName);
    }
    final text = Theme.of(context).textTheme;
    return FutureBuilder(
      future: _districts,
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <String, List<String>>{};
        final chosen = _districtId == null || all.isEmpty
            ? null
            : districtFromCanonicalId(all, _districtId!);
        return _step(Icons.place_rounded, l10n.placePrompt,
            chosen == null ? l10n.placePromptDesc : l10n.askPlaceMore, [
          if (chosen != null)
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: ShongjogTheme.space2,
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: ShongjogTheme.toneInk(
                          context, SemanticTone.success)),
                  Flexible(
                      child: Text(chosen.district, style: text.titleLarge)),
                ],
              ),
            ),
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final e in all.entries)
                  ExpansionTile(
                    // Closes again after a choice.
                    key: ValueKey((e.key, _districtId)),
                    title: Text(e.key, style: text.titleMedium),
                    children: [
                      for (final d in e.value)
                        ListTile(
                          title: Text(d, style: text.bodyLarge),
                          selected: chosen?.district == d,
                          onTap: () =>
                              _savePlace(districtCanonicalId(all, e.key, d)),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ]);
      },
    );
  }

  Widget _personPage() {
    final l10n = AppLocalizations.of(context);
    return _step(
        Icons.person_add_rounded, l10n.askTellTitle, l10n.askTellDesc, [
      TextField(
        controller: _personController,
        maxLength: 50,
        textInputAction: TextInputAction.next,
        decoration:
            InputDecoration(labelText: l10n.askTellName, counterText: ''),
      ),
      TextField(
        controller: _phoneController,
        maxLength: 20,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        onChanged: (_) {
          if (_phoneBad) setState(() => _phoneBad = false);
        },
        decoration: InputDecoration(
          labelText: l10n.phoneLabel,
          counterText: '',
          errorText: _phoneBad ? l10n.askPhoneBad : null,
        ),
      ),
      TextField(
        controller: _nameController,
        maxLength: 50,
        textInputAction: TextInputAction.done,
        decoration:
            InputDecoration(labelText: l10n.askYourName, counterText: ''),
      ),
    ]);
  }

  Widget _permissionsPage() {
    final l10n = AppLocalizations.of(context);
    return _step(Icons.verified_user_rounded, l10n.askPermTitle,
        l10n.askPermHint, [
      for (final p in _permissions) _permissionItem(p, l10n),
      TextButton(onPressed: _askAll, child: Text(l10n.askPermAll)),
    ]);
  }

  Widget _finishPage() {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return _step(
        Icons.check_circle_rounded, l10n.onboardingReady, l10n.askFinishTry, [
      FilledButton.icon(
        onPressed: _testWarning,
        icon: const Icon(Icons.notifications_active_rounded),
        label: Text(l10n.warnNotifyTestSend),
      ),
      OutlinedButton.icon(
        onPressed: () => _finishTo(AppRoutes.planner),
        icon: const Icon(Icons.assignment_turned_in_rounded),
        label: Text(l10n.askFinishPlan),
      ),
      // An extra for later, after the person already feels ready.
      Text(l10n.onboardingModelTitle,
          textAlign: TextAlign.center, style: text.titleMedium),
      Text(l10n.onboardingModelHint,
          textAlign: TextAlign.center, style: text.bodyMedium),
    ]);
  }

  Widget _permissionItem(Permission permission, AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final (icon, title, desc) = _why(permission, l10n);
    return Row(
      spacing: ShongjogTheme.space3,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.titleMedium),
              Text(desc, style: text.bodySmall),
            ],
          ),
        ),
        if (_granted.contains(permission))
          Icon(Icons.check_circle_rounded,
              color: ShongjogTheme.toneInk(context, SemanticTone.success),
              semanticLabel: title)
        else
          Semantics(
            label: title,
            child: FilledButton.tonal(
              // The theme's buttons fill the width; in a row that leaves
              // no room for the text.
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => _ask(permission),
              child: Text(l10n.permissionAllow),
            ),
          ),
      ],
    );
  }

  Widget _bottomBar() {
    if (_page == _pages - 1) return _finalPageActions();
    return _walkingActions();
  }

  Widget _walkingActions() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pageDots(activeColor: cs.primary, inactiveColor: cs.outlineVariant),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: _goToHome,
                child: Text(AppLocalizations.of(context).skip),
              ),
              if (_page > 0) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: AppLocalizations.of(context).back,
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ],
              // Voice guidance: the one affordance a user who cannot read
              // Bangla needs. Tapping it reads the page aloud AND turns
              // guidance on for the pages that follow.
              // Takes the free space and wraps, so large text can never push
              // the Next button off the screen.
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: _speakCurrentPage,
                    icon: const Icon(Icons.volume_up_rounded, size: 20),
                    label: Text(AppLocalizations.of(context).onboardingSpeak),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: AppLocalizations.of(context).next,
                onPressed: _next,
                icon: const Icon(Icons.arrow_forward_rounded),
                iconSize: 24,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _finalPageActions() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pageDots(activeColor: cs.primary, inactiveColor: cs.outlineVariant),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _finishTo(AppRoutes.settings),
                  icon: const Icon(Icons.settings_rounded),
                  label: Text(AppLocalizations.of(context).settingsTitle),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _goToHome,
                  icon: const Icon(Icons.home_rounded),
                  label: Text(AppLocalizations.of(context).goToHome),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Wraps, so that large text pushes nothing off the screen.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(AppLocalizations.of(context).back),
                ),
                // Voice guidance stays available on the last page too.
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: _speakCurrentPage,
                  icon: const Icon(Icons.volume_up_rounded, size: 20),
                  label: Text(AppLocalizations.of(context).onboardingSpeak),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageDots({
    required Color activeColor,
    required Color inactiveColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_pages, (i) {
        final active = i == _page;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
