import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/locale_controller.dart';
import '../../features/voice/tts_service.dart';
import '../../l10n/app_localizations.dart';

/// First-run onboarding: welcome → permissions rationale → model download hint.
///
/// Shown only when `pref_has_onboarded` is false. The user can skip any step
/// but the rationale is shown so they understand why each permission matters.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _tts = TtsService();
  int _page = 0;

  /// Voice guidance is OFF until the user taps "কথা বলুন". That tap IS
  /// the consent: after it, every page is read aloud as it appears, so
  /// a user who cannot read Bangla can follow the whole flow. Nothing
  /// is ever spoken before that (no auto-playing audio without consent).
  bool _voiceGuidance = false;

  static const _pages = 4;

  final Set<Permission> _granted = {};

  /// One permission per tap, next to the reason for it. Asking here, while
  /// the user is calm, is what lets an SOS leave without a system dialog.
  Future<void> _ask(Permission permission) async {
    try {
      final status = await permission.request();
      if (status.isPermanentlyDenied) await openAppSettings();
      if (mounted && status.isGranted) {
        setState(() => _granted.add(permission));
      }
    } catch (e) {
      debugPrint('[Onboarding] permission request failed: $e');
    }
  }

  /// The spoken text for [page] — title plus the lines that matter,
  /// built from the same l10n strings the page shows.
  String _pageSpeech(int page) {
    final l10n = AppLocalizations.of(context);
    switch (page) {
      case 0:
        return '${l10n.onboardingWelcome}. ${l10n.onboardingDesc}';
      case 1:
        return '${l10n.onboardingYourName}. ${l10n.onboardingNameDesc}';
      case 2:
        return '${l10n.onboardingPermRequired}. '
            '${l10n.onboardingNotify}: ${l10n.onboardingNotifyDesc}. '
            '${l10n.onboardingMic}: ${l10n.onboardingMicDesc}. '
            '${l10n.onboardingGps}: ${l10n.onboardingGpsDesc}. '
            '${l10n.onboardingPhone}: ${l10n.onboardingPhoneDesc}. '
            '${l10n.onboardingPermHint}';
      default:
        return '${l10n.onboardingModelTitle}. ${l10n.onboardingModelDesc}';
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

  @override
  void dispose() {
    _nameController.dispose();
    _pageController.dispose();
    // Stop any in-flight speech — the flow is over.
    try {
      _tts.stop();
    } catch (_) {}
    super.dispose();
  }

  void _next() async {
    await _saveName();
    if (_page < _pages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _goToHome();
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

  Future<void> _goToHome() async {
    await _saveName();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pref_has_onboarded', true);
    if (!mounted) return;
    widget.onComplete();
  }

  Future<void> _goToSettings() async {
    // Capture Navigator BEFORE the await chain (audit F12, 2026-09-08).
    // onComplete() pops the onboarding route, so using context after
    // it returns would push the settings route onto the wrong
    // navigator. The captured navigator is also what pushNamedSafe
    // routes through, so this keeps the navigate-after-pop pattern
    // honest.
    final navigator = Navigator.of(context);
    await _saveName();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pref_has_onboarded', true);
    if (!mounted) return;
    widget.onComplete();
    // Use the captured navigator (not `context`'s navigator, which
    // may be the one we just popped).
    navigator.pushNamed(AppRoutes.settings);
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
                onPageChanged: (i) {
                  setState(() => _page = i);
                  // Voice guidance continues once the user has opted in.
                  if (_voiceGuidance) _speakCurrentPage();
                },
                children: [
                  _welcomePage(),
                  _profilePage(),
                  _permissionsPage(),
                  _modelPage(),
                ],
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _welcomePage() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'bn',
                  label: Text(AppLocalizations.of(context).langBn),
                ),
                ButtonSegment(
                  value: 'en',
                  label: Text(AppLocalizations.of(context).langEn),
                ),
              ],
              selected: {localeController.languageCode},
              onSelectionChanged: (s) {
                final locale = switch (s.first) {
                  'en' => const Locale('en'),
                  _ => const Locale('bn'),
                };
                localeController.setLocale(locale);
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          const SizedBox(height: 32),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.shield_rounded,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            AppLocalizations.of(context).onboardingWelcome,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).onboardingDesc,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ShongjogTheme.bodyFloor,
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _profilePage() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_outline_rounded,
              size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).onboardingYourName,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).onboardingNameDesc,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ShongjogTheme.bodyFloor,
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _nameController,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context).onboardingNameLabel,
              hintText: AppLocalizations.of(context).onboardingNameHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ShongjogTheme.radius),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _permissionsPage() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.admin_panel_settings_outlined,
              size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).onboardingPermRequired,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          _permissionItem(
            icon: Icons.notifications_rounded,
            title: AppLocalizations.of(context).onboardingNotify,
            desc: AppLocalizations.of(context).onboardingNotifyDesc,
            permission: Permission.notification,
          ),
          _permissionItem(
            icon: Icons.mic_rounded,
            title: AppLocalizations.of(context).onboardingMic,
            desc: AppLocalizations.of(context).onboardingMicDesc,
            permission: Permission.microphone,
          ),
          _permissionItem(
            icon: Icons.location_on_rounded,
            title: AppLocalizations.of(context).onboardingGps,
            desc: AppLocalizations.of(context).onboardingGpsDesc,
            permission: Permission.locationWhenInUse,
          ),
          _permissionItem(
            icon: Icons.sms_rounded,
            title: AppLocalizations.of(context).onboardingPhone,
            desc: AppLocalizations.of(context).onboardingPhoneDesc,
            permission: Permission.sms,
          ),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).onboardingPermHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _modelPage() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The flow ENDS on a success, not on a chore: the model is an
          // optional extra that comes after the user already feels ready.
          Icon(Icons.check_circle_rounded,
              size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).onboardingReady,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).onboardingModelTitle,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).onboardingModelDesc,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ShongjogTheme.bodyFloor,
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).onboardingModelHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _permissionItem({
    required IconData icon,
    required String title,
    required String desc,
    required Permission permission,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: ShongjogTheme.iconBadge(context),
            child: Icon(icon, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500)),
                Text(desc,
                    style: TextStyle(
                        fontSize: 14,
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_granted.contains(permission))
            Icon(Icons.check_circle_rounded,
                color: ShongjogTheme.success, semanticLabel: title)
          else
            Semantics(
              label: title,
              child: FilledButton.tonal(
                // The theme's buttons fill the width; in a row that leaves
                // no room for the text.
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => _ask(permission),
                child: Text(AppLocalizations.of(context).permissionAllow),
              ),
            ),
        ],
      ),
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
                  onPressed: _goToSettings,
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
          Row(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(AppLocalizations.of(context).back),
                ),
              ),
              const Spacer(),
              // Voice guidance stays available on the last page too.
              OutlinedButton.icon(
                onPressed: _speakCurrentPage,
                icon: const Icon(Icons.volume_up_rounded, size: 20),
                label: Text(AppLocalizations.of(context).onboardingSpeak),
              ),
            ],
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
