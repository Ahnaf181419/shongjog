import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/model_manager.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import 'emergency_actions.dart';
import 'sms_feedback.dart';
import 'sos_function_schema.dart';
import 'sos_sms_template.dart';

/// SOS composer — takes panicked voice/text input, passes it through
/// Gemma's function-calling to produce a structured dispatch report,
/// and lets the user review + send as SMS to 999.
///
/// Note: the actual model call requires a device with the model loaded.
/// On this screen the user can manually edit all fields as a fallback.
///
/// When the triage wizard hands off to 999 it pushes this screen with
/// `arguments: triageState.shareableSosText()`. The composer reads that
/// argument from [ModalRoute] in [didChangeDependencies] and seeds the
/// input field so the operator sees the casualty state without the
/// bystander re-typing under stress.
class SosComposerScreen extends StatefulWidget {
  const SosComposerScreen({super.key});

  @override
  State<SosComposerScreen> createState() => _SosComposerScreenState();
}

class _SosComposerScreenState extends State<SosComposerScreen> {
  final _inputController = TextEditingController();
  final _locationController = TextEditingController();
  final _hazardController = TextEditingController();
  final _casualtyController = TextEditingController();
  final _injuriesController = TextEditingController();
  final _needsController = TextEditingController();
  final _accessController = TextEditingController();

  final ModelManager _model = modelManager;
  bool _isProcessing = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSender());
  }

  bool _initialBodySeededed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialBodySeededed) return;
    _initialBodySeededed = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && args.isNotEmpty) {
      _inputController.text = args;
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _locationController.dispose();
    _hazardController.dispose();
    _casualtyController.dispose();
    _injuriesController.dispose();
    _needsController.dispose();
    _accessController.dispose();
    super.dispose();
  }

  /// Build the SMS preview from the current field values. The description is
  /// always included: the structured fields are optional, and a triage
  /// hand-off arrives only as a description.
  String get _smsPreview {
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    return buildSosSmsBody({
      'description': text(_inputController),
      'location': text(_locationController),
      'hazard_type': text(_hazardController),
      'casualty_count': text(_casualtyController),
      'injuries': text(_injuriesController),
      'immediate_needs': [?text(_needsController)],
      'access_notes': text(_accessController),
      'name': _name,
      'phone': _phone,
      'map': _mapsLink,
    });
  }

  String? _name;
  String? _phone;
  String? _mapsLink;

  /// Who and where, filled in without asking. Best-effort.
  Future<void> _loadSender() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    String? pref(String key) {
      final v = prefs.getString(key)?.trim() ?? '';
      return v.isEmpty ? null : v;
    }

    setState(() {
      _name = pref('user_name');
      _phone = pref('user_phone');
    });
    final gps = await quickLocation();
    if (!mounted || gps == null) return;
    setState(() => _mapsLink = mapsLink(gps.lat, gps.lon));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sosReportTitle),
        backgroundColor: cs.errorContainer,
        foregroundColor: cs.onErrorContainer,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Input section
          Text(l10n.sosDescribeHeading,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _inputController,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              // A label (not a hint): the hint disappears once the user
              // types, and an unlabelled field is a dead end for a
              // screen reader. The label sits inline while the field is
              // empty, exactly where the hint was.
              labelText: l10n.sosDescribeHint,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  Icons.auto_fix_high_rounded,
                  // Icon-only button — the semantic label is the name
                  // TalkBack reads (a tooltip is not).
                  semanticLabel: l10n.sosAiTooltip,
                ),
                tooltip: l10n.sosAiTooltip,
                onPressed: _isProcessing ? null : _processWithAi,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Structured fields
          Text(l10n.sosStructuredHeading,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _field(l10n.sosFieldLocation, _locationController, l10n.sosFieldLocationHint),
          _field(l10n.sosFieldHazard, _hazardController, l10n.sosFieldHazardHint),
          _field(l10n.sosFieldInjured, _casualtyController, l10n.sosFieldInjuredHint, keyboard: true),
          _field(l10n.sosFieldInjury, _injuriesController, l10n.sosFieldInjuryHint),
          _field(l10n.sosFieldUrgent, _needsController, l10n.sosFieldUrgentHint),
          _field(l10n.sosFieldAccess, _accessController, l10n.sosFieldAccessHint),
          const SizedBox(height: 24),

          // SMS Preview
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.sms_rounded, size: 16, color: cs.primary),
                    const SizedBox(width: 4),
                    Text(l10n.sosSmsPreview,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: cs.primary)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _smsPreview,
                  style: TextStyle(
                      fontSize: 14, color: cs.onSurface, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          // main_shell pattern (audit F13): the label names the action and
          // what it sends. The inner button keeps handling sighted taps.
          child: Semantics(
            button: true,
            enabled: !_sending,
            label: '${l10n.sosSendButton} — ${l10n.sosReportTitle}',
            onTap: _sending ? null : _sendSos,
            child: ExcludeSemantics(
              child: FilledButton.icon(
                onPressed: _sending ? null : _sendSos,
                icon: const Icon(Icons.send_rounded),
                label: Text(l10n.sosSendButton),
                style: FilledButton.styleFrom(
                  backgroundColor: cs.error,
                  foregroundColor: cs.onError,
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String hint,
      {bool keyboard = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Future<void> _processWithAi() async {
    final l10n = AppLocalizations.of(context);
    final input = _inputController.text.trim();
    if (input.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.sosEmptyInputError)),
      );
      return;
    }

    setState(() => _isProcessing = true);

    if (!_model.isReady) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.sosModelNotReady),
          duration: Duration(seconds: 2),
        ),
      );
      setState(() => _isProcessing = false);
      return;
    }

    try {
      final prompt = _buildSosPrompt(input);
      final raw = await _model.generateStructured(
        prompt: prompt,
        tools: const [sosReportTool],
      );
      if (!mounted) return;
      if (raw == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.sosAiFailed),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
      final fields = _parseToolCallResponse(raw);
      if (fields != null) _applyExtractedFields(fields);
    } catch (e) {
      debugPrint('[SosComposer] AI extraction failed: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  String _buildSosPrompt(String input) {
    return '''তুমি একজন বাংলাদেশি জরুরি সহায়তা সহকারী। নিচের বর্ণনা থেকে একটি কাঠামোবদ্ধ SOS রিপোর্ট বের করো।
সবকিছু বাংলায় লেখো।

অবস্থা: $input''';
  }

  /// Extract the tool-call arguments from the raw SDK JSON. The format
  /// varies across SDK versions — we look for the first key that contains
  /// "submit_sos_report" or fall back to scanning for known field names.
  Map<String, dynamic>? _parseToolCallResponse(String raw) {
    try {
      final dynamic parsed = jsonDecode(raw);
      // Case 1: structured tool_calls array
      if (parsed is Map<String, dynamic>) {
        final calls = parsed['tool_calls'] as List?;
        if (calls != null && calls.isNotEmpty) {
          final first = calls.first as Map<String, dynamic>;
          final fn = first['function'] as Map<String, dynamic>?;
          if (fn != null && fn['arguments'] != null) {
            final args = fn['arguments'];
            if (args is String) return jsonDecode(args) as Map<String, dynamic>;
            if (args is Map<String, dynamic>) return args;
          }
        }
        // Case 2: flat map with field names directly
        if (parsed.containsKey('location') ||
            parsed.containsKey('hazard_type')) {
          return parsed;
        }
      }
    } catch (e) {
      debugPrint('[SosComposer] JSON parse failed: $e');
    }
    return null;
  }

  void _applyExtractedFields(Map<String, dynamic> fields) {
    if (fields['location'] != null) {
      _locationController.text = fields['location'].toString();
    }
    if (fields['hazard_type'] != null) {
      _hazardController.text = fields['hazard_type'].toString();
    }
    if (fields['casualty_count'] != null) {
      _casualtyController.text = fields['casualty_count'].toString();
    }
    if (fields['injuries'] != null) {
      _injuriesController.text = fields['injuries'].toString();
    }
    final needs = fields['immediate_needs'];
    if (needs is List && needs.isNotEmpty) {
      _needsController.text = needs.join(', ');
    }
    if (fields['access_notes'] != null) {
      _accessController.text = fields['access_notes'].toString();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).sosAiSuccess),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _sendSos() async {
    if (_sending) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      final report = await EmergencyActions.sendSos(_smsPreview);
      if (!mounted) return;
      // The screen stays open: the report may need a retry, and calling 999
      // is still the next step.
      messenger.showSnackBar(
        SnackBar(
          content: Text(sosFeedback(l10n, report)),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: l10n.emergencyCall,
            onPressed: () => EmergencyActions.dial(EmergencyActions.police),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
