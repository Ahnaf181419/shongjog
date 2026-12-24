import 'dart:async';
import 'dart:typed_data';

// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:latlong2/latlong.dart';
import 'package:shongjog/core/cloud_write.dart';
import 'package:shongjog/core/community_report_service.dart';
import 'package:shongjog/features/damage_scanner/damage_scan_service.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import '../admin/map_picker_screen.dart';
import 'community_report_models.dart';
import 'community_report_strings_loader.dart';
import 'community_reports_list.dart';
import 'report_photo.dart';

/// The citizen's damage report form.
///
/// One volunteer, one screen: what kind of damage, where, what happened, and
/// whether somebody needs help. The report goes to the coordinator panel as
/// `pending` and is reviewed there — the same self-service loop the campaign
/// requests already use, and the one the retention story rests on.
///
/// The damage vocabulary is the damage scanner's, so a report filed by hand
/// and one detected by the scanner describe the same thing.
class CommunityReportScreen extends StatefulWidget {
  /// Injected in tests; the app-wide singleton otherwise.
  final CommunityReportService? service;

  const CommunityReportScreen({super.key, this.service});

  @override
  State<CommunityReportScreen> createState() => _CommunityReportScreenState();
}

class _CommunityReportScreenState extends State<CommunityReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _injuredController = TextEditingController();

  /// The damage types a citizen can pick. `unknown` is a scanner artefact —
  /// it means "the model could not tell" — so it is not offered here.
  static final List<DamageType> _pickableTypes = DamageType.values
      .where((t) => t != DamageType.unknown)
      .toList();

  DamageType? _damageType;
  LatLng? _pin;
  bool _needsHelp = false;
  Uint8List? _photo;
  bool _sending = false;

  /// Set once the citizen has tried to submit, so the damage-type error
  /// only appears after an attempt rather than on a pristine form.
  bool _attempted = false;

  CommunityReportStrings _strings = cachedCommunityReport;
  bool _stringsLoaded = false;

  CommunityReportService get _service =>
      widget.service ?? communityReportService;

  @override
  void initState() {
    super.initState();
    unawaited(_service.initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stringsLoaded) return;
    _stringsLoaded = true;
    unawaited(_loadStrings(Localizations.localeOf(context).languageCode));
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    _injuredController.dispose();
    super.dispose();
  }

  Future<void> _loadStrings(String locale) async {
    final strings = await ensureCommunityReportStrings(locale);
    if (!mounted) return;
    setState(() => _strings = strings);
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(builder: (_) => MapPickerScreen(initialLocation: _pin)),
    );
    if (result == null || !mounted) return;
    setState(() => _pin = result);
  }

  Future<void> _submit() async {
    setState(() => _attempted = true);
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid || _damageType == null || _sending) return;

    final report = CommunityReport(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      damageType: _damageType!,
      latitude: _pin?.latitude ?? 0,
      longitude: _pin?.longitude ?? 0,
      locationLabel: _locationController.text.trim(),
      description: _descriptionController.text.trim(),
      needsHelp: _needsHelp,
      injuredCount: int.tryParse(_injuredController.text.trim()) ?? 0,
      createdAt: DateTime.now(),
    );

    setState(() => _sending = true);
    final sent = await _service.submit(report, photo: _photo);
    if (!mounted) return;
    setState(() => _sending = false);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (sent) {
          (report: WriteResult.failed, photo: _) => _strings.submitFailed,
          (report: WriteResult.queued, photo: _) => l10n.consoleReportQueued,
          (report: _, photo: WriteResult.failed) => l10n.consolePhotoNotSent,
          (report: _, photo: WriteResult.queued) => l10n.consolePhotoLater,
          _ => l10n.communityReportSent,
        }),
      ),
    );
    if (sent.report == WriteResult.failed) return;
    // A second report should not have to be typed over the first.
    setState(() {
      _damageType = null;
      _pin = null;
      _photo = null;
      _needsHelp = false;
      _attempted = false;
      _locationController.clear();
      _descriptionController.clear();
      _injuredController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.communityReportTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_rounded),
            tooltip: l10n.communityMyReports,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CommunityReportsList(service: widget.service),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        // Not a ListView: on Flutter 3.50 a FormField inside a sliver list
        // loses its validation error whenever an ancestor rebuilds that
        // list — and this form rebuilds on every state change it makes. The
        // repo's other forms (the settings dialog, the admin login) use the
        // same scroll-view-plus-column shape for the same reason.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.damageTypeLabel, style: tt.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in _pickableTypes)
                    ChoiceChip(
                      label: Text(type.label(l10n)),
                      selected: _damageType == type,
                      onSelected: (_) => setState(() => _damageType = type),
                    ),
                ],
              ),
              if (_attempted && _damageType == null) ...[
                const SizedBox(height: 8),
                Text(
                  _strings.typeRequired,
                  style: tt.bodySmall?.copyWith(color: cs.error),
                ),
              ],
              const SizedBox(height: 20),
              TextFormField(
                controller: _locationController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: _strings.locationLabel,
                  hintText: _strings.locationHint,
                  prefixIcon: const Icon(Icons.place_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? _strings.locationRequired
                    : null,
              ),
              const SizedBox(height: 12),
              // The pin is a refinement, not a requirement: the area name above
              // is what makes the report actionable, and the map needs a network
              // this app cannot promise.
              OutlinedButton.icon(
                onPressed: _pickLocation,
                icon: Icon(
                  _pin == null ? Icons.map_rounded : Icons.check_circle_rounded,
                ),
                label: Text(
                  _pin == null ? _strings.mapPrompt : _strings.mapSelected,
                ),
              ),
              if (_pin != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${_pin!.latitude.toStringAsFixed(4)}, '
                  '${_pin!.longitude.toStringAsFixed(4)}',
                  style: tt.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
              const SizedBox(height: 20),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: _strings.descriptionLabel,
                  hintText: _strings.descriptionHint,
                  prefixIcon: const Icon(Icons.description_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? _strings.descriptionRequired
                    : null,
              ),
              const SizedBox(height: 8),
              ReportPhotoField(
                photo: _photo,
                onChanged: (photo) => setState(() => _photo = photo),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                title: Text(l10n.communityNeedHelp),
                value: _needsHelp,
                onChanged: (v) => setState(() => _needsHelp = v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _injuredController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.communityInjured,
                  prefixIcon: const Icon(Icons.medical_services_rounded),
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return null;
                  final n = int.tryParse(text);
                  if (n == null || n < 0) return _strings.injuredInvalid;
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Text(l10n.trustReportNotice, style: tt.bodyMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: const Icon(Icons.send_rounded),
                label: Text(l10n.communityReportSubmit),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
