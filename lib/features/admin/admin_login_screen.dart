import 'package:flutter/material.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/firebase_auth_service.dart';
import '../safe_beacon/safety_status_service.dart';
import 'campaign_request.dart';
import '../../core/community_report_service.dart';
import '../../core/device_registry_service.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key, this.auth});

  /// Injectable for tests; the app uses the shared [firebaseAuthService].
  final FirebaseAuthService? auth;

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _errorMessage;
  bool _obscurePassword = true;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    // The button used to stay live across the await below — a double tap
    // fired two sign-ins and two `pushReplacementNamed` calls.
    if (_busy) return;

    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    final result = await (widget.auth ?? firebaseAuthService)
        .signInAdmin(_emailController.text.trim(), _passwordController.text);
    if (result == AdminSignInResult.success) {
      // Re-issue the Firestore queries as an admin: the panel needs pending
      // campaigns, the safety feed and the device roster, none of which a
      // non-admin subscription returns.
      campaignRequestService.refreshSubscription();
      safetyStatusService.refreshSubscription();
      deviceRegistryService.refreshSubscription();
      communityReportService.refreshSubscription();
      if (!mounted) return;
      // Navigate to Admin Panel and remove Login screen from history
      Navigator.pushReplacementNamed(context, AppRoutes.adminPanel);
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = false;
      _errorMessage = switch (result) {
        AdminSignInResult.notAdmin => l10n.adminLoginNotAdmin,
        AdminSignInResult.offline => l10n.adminLoginOffline,
        _ => l10n.adminLoginError,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.adminLoginTitle),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Icon in a tinted, rounded badge — not a bare floating
                  // icon — matching the same "icon badge" motif used
                  // throughout the panel/tiles once past this gate. It's
                  // the first thing an admin sees, so it's the first
                  // place the privileged-area identity should read as
                  // intentional rather than a stock Material default.
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: ShongjogTheme.iconBadge(context),
                      child: Icon(
                        Icons.admin_panel_settings_rounded,
                        size: 48,
                        color: cs.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.adminLoginHeading,
                    style: tt.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.adminLoginSubtitle,
                    style: tt.bodyMedium?.copyWith(
                      color: ShongjogTheme.bodySecondary(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: ShongjogTheme.toneFill(
                                context, SemanticTone.danger)
                            .withValues(alpha: 0.1),
                        borderRadius:
                            BorderRadius.circular(ShongjogTheme.radiusSm),
                        border: Border.all(
                          color: ShongjogTheme.toneFill(
                              context, SemanticTone.danger),
                        ),
                      ),
                      // Paired with an icon, not colour alone (§6,
                      // "Colour-only signaling").
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 20,
                            color: ShongjogTheme.toneInk(
                                context, SemanticTone.danger),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _errorMessage!,
                              style: tt.bodyMedium?.copyWith(
                                color: ShongjogTheme.toneInk(
                                    context, SemanticTone.danger),
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _emailController,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    // No `border:` override — the app's own themed
                    // inputDecorationTheme (filled, tinted, rounded to
                    // match every other field in the app) was previously
                    // being overridden here with a bare, sharp-cornered,
                    // unfilled OutlineInputBorder(), making the login
                    // screen — the very first thing an admin sees — look
                    // like a different, more generic app.
                    decoration: InputDecoration(
                      labelText: l10n.adminUsernameLabel,
                      prefixIcon: const Icon(Icons.mail_rounded),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return l10n.adminUsernameValidator;
                      }
                      return null;
                    },
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_busy,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: l10n.adminPasswordLabel,
                      prefixIcon: const Icon(Icons.lock_rounded),
                      // An admin types this on a projector-mirrored phone.
                      // Being able to check what was typed, once, beats
                      // three failed silent attempts on stage.
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? l10n.adminPasswordShow
                            : l10n.adminPasswordHide,
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return l10n.adminPasswordValidator;
                      }
                      return null;
                    },
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _handleLogin(),
                  ),
                  const SizedBox(height: 24),
                  // No local style. This button carried its own 16dp
                  // padding and a 12dp radius, so the first control an admin
                  // ever touches was a different height and a different
                  // corner from every other button in the app.
                  FilledButton(
                    onPressed: _busy ? null : _handleLogin,
                    child: _busy
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: cs.onPrimary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(l10n.adminSigningIn, style: tt.labelLarge),
                            ],
                          )
                        : Text(l10n.adminLoginButton, style: tt.labelLarge),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
