import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../core/api_key_store.dart';
import '../../core/bangla_numerals.dart';
import '../../core/embedder_service.dart';
import '../../core/model_manager.dart';
import '../../core/device_capability.dart';
import '../../l10n/app_localizations.dart';
import '../../main.dart';

class ModelPickerSection extends StatefulWidget {
  const ModelPickerSection({super.key});

  @override
  State<ModelPickerSection> createState() => _ModelPickerSectionState();
}

class _ModelPickerSectionState extends State<ModelPickerSection> {
  List<ModelRecommendation>? _recommendations;
  DeviceTier? _tier;
  Map<ModelVariant, int> _storageUsage = {};
  int _totalStorage = 0;
  bool _supported = true;
  bool _wifiOnly = true;

  @override
  void initState() {
    super.initState();
    modelManager.addListener(_onModelChanged);
    _initData();
  }

  Future<void> _initData() async {
    final tier = await DeviceCapability.detectTier();
    final recs = await DeviceCapability.getRecommendations();
    final supported = await DeviceCapability.supportsLocalModel();
    if (mounted) {
      setState(() {
        _supported = supported;
        _tier = tier;
        _recommendations = recs;
      });
      // Defer disk checks to avoid triggering setState during layout
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        int total = 0;
        final usage = <ModelVariant, int>{};
        for (final rec in recs) {
          await modelManager.markReadyIfOnDisk(rec.variant);
          try {
            final size = await modelManager.getVariantSizeBytes(rec.variant);
            usage[rec.variant] = size;
            total += size;
          } catch (_) {
            // getVariantSizeBytes uses dart:io File — unsupported on web
          }
        }
        if (mounted) {
          setState(() {
            _storageUsage = usage;
            _totalStorage = total;
          });
        }
      });
    }
  }

  void _onModelChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    modelManager.removeListener(_onModelChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_recommendations == null) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final cs = Theme.of(context).colorScheme;

    // Convert tier to user-friendly string
    String ramText = '';
    String tierBadge = '';
    final l10n = AppLocalizations.of(context);
    if (_tier == DeviceTier.low) {
      ramText = l10n.modelRamLow;
      tierBadge = l10n.modelTierLight;
    }
    if (_tier == DeviceTier.mid) {
      ramText = l10n.modelRamMid;
      tierBadge = l10n.modelTierMedium;
    }
    if (_tier == DeviceTier.high) {
      ramText = l10n.modelRamHigh;
      tierBadge = l10n.modelTierPowerful;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Flexible: the label is long Bangla text and the badge is
              // fixed-width, so on a narrow phone (or with a large system
              // text scale) an unconstrained Text overflows the row.
              Flexible(
                child: Text(l10n.modelRamLabel(ramText), style: TextStyle(
                  fontFamily: ShongjogTheme.fontFamily,
                  fontFamilyFallback: ShongjogTheme.fontFallback,
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                )),
              ),
              const SizedBox(width: 8),
              _TierBadge(tierBadge),
            ],
          ),
        ),
        if (_totalStorage > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              l10n.modelStorageUsed(DeviceCapability.formatBytes(
                  _totalStorage,
                  localeCode: l10n.localeName)),
              style: TextStyle(
                fontFamily: ShongjogTheme.fontFamily,
                fontFamilyFallback: ShongjogTheme.fontFallback,
                color: cs.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          ),
        if (!_supported)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.modelNeedsAndroid11),
          )
        else ...[
          const _EmbedderStatusRow(),
          SwitchListTile(
            title: Text(l10n.modelWifiOnly),
            subtitle: Text(l10n.modelWifiOnlyDesc),
            value: _wifiOnly,
            onChanged: (v) => setState(() => _wifiOnly = v),
          ),
        ],
        // Unverified variants (broken URL / guessed size) are not offered. On
        // a phone too old to run them, only a file already here is listed, so
        // it can be deleted.
        ..._recommendations!
            .where((r) => _supported
                ? r.available
                : (_storageUsage[r.variant] ?? 0) > 0)
            .map((r) => _ModelCard(
          rec: r,
          wifiOnly: _wifiOnly,
          canDownload: _supported,
          storageUsage: _storageUsage[r.variant] ?? 0,
          l10n: l10n,
        )),
      ],
    );
  }
}

/// One-line semantic-search status under the model cards. When the
/// embedder is not yet installed, surfaces an Install button that opens
/// a token-entry dialog and triggers [EmbedderService.install].
class _EmbedderStatusRow extends StatefulWidget {
  const _EmbedderStatusRow();

  @override
  State<_EmbedderStatusRow> createState() => _EmbedderStatusRowState();
}

class _EmbedderStatusRowState extends State<_EmbedderStatusRow> {
  final ApiKeyStore _apiKeyStore = ApiKeyStore();
  bool _busy = false;
  double? _progress;

  @override
  void initState() {
    super.initState();
    embedderService.refreshStatus();
  }

  Future<void> _showInstallDialog() async {
    final existing = await _apiKeyStore.getHfToken();
    if (!mounted) return;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => _EmbedderTokenDialog(
        existingToken: existing,
      ),
    );
    if (!mounted) return;
    if (result == null || result.trim().isEmpty) return;
    await _apiKeyStore.saveHfToken(result);
    await _runInstall(result);
  }

  Future<void> _runInstall(String hfToken) async {
    setState(() {
      _busy = true;
      _progress = 0.0;
    });
    final l10n = AppLocalizations.of(context);
    final messenger = scaffoldMessengerKey.currentState;
    try {
      await embedderService.install(
        hfToken: hfToken,
        onModelProgress: (p) {
          if (!mounted) return;
          setState(() => _progress = p / 100.0);
        },
        onTokenizerProgress: (p) {
          if (!mounted) return;
          setState(() => _progress = p / 100.0);
        },
      );
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.embedderInstallSuccess)),
      );
    } catch (e) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.embedderInstallFailed('$e'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: embedderService,
      builder: (context, _) {
        final status = embedderService.status;
        final active = status == EmbedderStatus.ready;
        // In a prebuilt APK the model is bundled — no install button, no
        // download. We still trigger one [install] call on first launch so
        // [flutter_gemma] copies the asset into its docs dir; that's
        // handled by [main.dart], not here.
        final showInstallCta = !active &&
            !_busy &&
            embedderService.source == EmbedderSource.network;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    active
                        ? Icons.travel_explore_rounded
                        : Icons.search_rounded,
                    size: 20,
                    color: active ? ShongjogTheme.success : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${l10n.modelSemanticTitle} — ${active ? l10n.modelSemanticActive : l10n.modelSemanticAbsent}',
                      style: TextStyle(
                        fontFamily: ShongjogTheme.fontFamily,
                        fontFamilyFallback: ShongjogTheme.fontFallback,
                        color: cs.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (showInstallCta) ...[
                    const SizedBox(width: 8),
                    TextButton.icon(
                      key: const ValueKey('embedder_install_button'),
                      onPressed: _showInstallDialog,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(l10n.embedderInstallButton),
                    ),
                  ],
                ],
              ),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 6,
                          backgroundColor: cs.primary.withValues(alpha: 0.15),
                          valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.embedderInstallProgress,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Dialog that asks for an HF access token. The token is kept locally
/// in [ApiKeyStore] and used by [EmbedderService.install].
class _EmbedderTokenDialog extends StatefulWidget {
  final String? existingToken;
  const _EmbedderTokenDialog({this.existingToken});

  @override
  State<_EmbedderTokenDialog> createState() => _EmbedderTokenDialogState();
}

class _EmbedderTokenDialogState extends State<_EmbedderTokenDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();

    _ctrl = TextEditingController(text: widget.existingToken ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.embedderInstallTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.embedderInstallBody),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.embedderTokenLabel,
              hintText: l10n.embedderTokenHint,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.embedderInstallCancel),
        ),
        FilledButton(
          key: const ValueKey('embedder_install_submit'),
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context, _ctrl.text),
          child: Text(l10n.embedderInstallButton),
        ),
      ],
    );
  }
}

class _TierBadge extends StatelessWidget {
  final String label;
  const _TierBadge(this.label);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLight = cs.brightness == Brightness.light;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isLight ? ShongjogTheme.ocean.withValues(alpha: 0.12) : ShongjogTheme.oceanBright.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: isLight ? ShongjogTheme.ocean : ShongjogTheme.oceanBright,
      )),
    );
  }
}

class _ModelCard extends StatelessWidget {
  final ModelRecommendation rec;
  final int storageUsage;
  final AppLocalizations l10n;
  final bool wifiOnly;
  final bool canDownload;
  const _ModelCard({
    required this.rec,
    required this.storageUsage,
    required this.l10n,
    required this.wifiOnly,
    required this.canDownload,
  });

  /// The app-wide `filledButtonTheme` sets `minimumSize: Size.fromHeight(52)`
  /// — a full-width CTA default, where the width is `double.infinity`. A Row
  /// offers its non-flex children unbounded width, so inheriting that default
  /// inside this card's button row throws "BoxConstraints forces an infinite
  /// width" and silently kills the whole card's layout. In-row buttons must
  /// therefore declare a finite minimum.
  static final ButtonStyle _inRowButtonStyle = FilledButton.styleFrom(
    visualDensity: VisualDensity.compact,
    minimumSize: const Size(0, 40),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = modelManager.getState(rec.variant);
    final progress = modelManager.getProgress(rec.variant);
    final isActive = modelManager.activeVariant == rec.variant;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: ShongjogTheme.cardDecoration(context).copyWith(
        border: Border.all(
          color: isActive ? cs.primary : ShongjogTheme.hairline(context),
          width: isActive ? 1.5 : 1.0,
        ),
        boxShadow: isActive ? [
          BoxShadow(
            color: cs.shadow.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ] : null,
      ),
      // The radio reads as selectable, so the whole card must be tappable —
      // an already-downloaded variant is switched by tapping it, not only via
      // the button below.
      child: InkWell(
        onTap: state == ModelState.ready && !isActive
            ? () => modelManager.setActiveVariant(rec.variant)
            : null,
        borderRadius: BorderRadius.circular(ShongjogTheme.radius),
        child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isActive ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  color: isActive ? cs.primary : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Wrap, not Row: on a 360dp phone (with the system text
                      // scale bumped) the label + badge overflow a Row.
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            rec.variant == ModelVariant.e2b
                                ? AppLocalizations.of(context).modelLightLabel
                                : AppLocalizations.of(context).modelPowerfulLabel,
                            style: const TextStyle(
                              fontFamily: ShongjogTheme.fontFamily,
                              fontFamilyFallback: ShongjogTheme.fontFallback,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          if (rec.recommended && !rec.advancedOnly)
                            _Badge(l10n.modelBadgeExpected, SemanticTone.success)
                          else if (rec.advancedOnly)
                            _Badge(l10n.modelBadgeAdvanced, SemanticTone.danger)
                          else
                            _Badge(l10n.modelBadgeHeavy, SemanticTone.danger)
                        ],
                      ),
                      Text(rec.sizeLabel(context), style: TextStyle(
                        fontFamily: ShongjogTheme.fontFamily,
                        fontFamilyFallback: ShongjogTheme.fontFallback,
                        color: cs.onSurfaceVariant,
                        fontSize: 14,
                      )),
                      Text(rec.descriptionLabel(context), style: TextStyle(
                        fontFamily: ShongjogTheme.fontFamily,
                        fontFamilyFallback: ShongjogTheme.fontFallback,
                        color: cs.onSurfaceVariant,
                        fontSize: 14,
                      )),
                    ],
                  ),
                ),
              ],
            ),
            
            if (state == ModelState.downloading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress ?? 0.0,
                        minHeight: 6,
                        backgroundColor: cs.primary.withValues(alpha: 0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.localeName == 'bn'
                          ? '${toBanglaDigits(((progress ?? 0) * 100).round().toString())}%'
                          : '${((progress ?? 0) * 100).round()}%',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
              
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  if (canDownload &&
                      (state == ModelState.notDownloaded ||
                          state == ModelState.failed))
                    FilledButton.icon(
                      onPressed: () => _download(context),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(
                          state == ModelState.failed ? l10n.modelRetry : l10n.modelDownload),
                      style: _inRowButtonStyle,
                    ),

                  if (state == ModelState.ready && !isActive)
                    FilledButton.icon(
                      onPressed: () => modelManager.setActiveVariant(rec.variant),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(l10n.modelActivate),
                      style: _inRowButtonStyle,
                    ),
                    
                  if (state == ModelState.ready && isActive)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12),
                      child: Text(l10n.modelActiveStatus,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: cs.primary)),
                    ),

                  if (storageUsage > 0) ...[
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        DeviceCapability.formatBytes(storageUsage,
                            localeCode: l10n.localeName),
                        style: TextStyle(
                          fontSize: 14,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],

                  if (state == ModelState.ready) ...[
                    const Spacer(),
                    OutlinedButton(
                      onPressed: () => _confirmDelete(context),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: cs.error,
                      ),
                      child: Text(l10n.modelDelete),
                    )
                  ]
                ],
              ),
            )
          ],
        ),
        ),
      ),
    );
  }

  /// Start the download in the background. The user can navigate away —
  /// progress is surfaced via [modelManager]'s ChangeNotifier on the Home
  /// AppBar chip. Completion / failure snackbars fire from the Home screen
  /// listener so they work even if this widget is long disposed.
  void _download(BuildContext context) {
    modelManager
        .ensureModel(variant: rec.variant, wifiOnly: wifiOnly)
        .catchError((e) {
      debugPrint('Model download failed (${rec.variant.name}): $e');
    });
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(l10n.modelDownloadStarted(rec.label)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.modelDeleteTitle),
        content: Text(
          l10n.modelDeleteBody(rec.variant == ModelVariant.e2b ? l10n.modelLightLabel : l10n.modelPowerfulLabel, rec.sizeLabel(context)),
        ),
        actions: [
          TextButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.modelCancel),
          ),
          FilledButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.modelDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await modelManager.deleteVariant(rec.variant);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.modelDeleted)),
        );
      }
    }
  }
}

/// Small status badge — tinted chip with a label.
///
/// Takes a [SemanticTone] rather than a raw colour so the tint and the ink
/// cannot drift apart: painting the label in the same mid-tone green as the
/// background put this badge at 2.57:1, well under the 4.5:1 floor.
class _Badge extends StatelessWidget {
  final String text;
  final SemanticTone tone;
  const _Badge(this.text, this.tone);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShongjogTheme.toneChip(context, tone),
      child: Text(text, style: TextStyle(
        fontSize: 14,
        color: ShongjogTheme.toneInk(context, tone),
        fontWeight: FontWeight.w700,
      )),
    );
  }
}
