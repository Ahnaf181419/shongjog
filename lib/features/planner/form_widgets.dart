import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/app_localizations.dart';

export '../../app/ui.dart' show ResultView, SectionLabel;

/// Shared form-building widgets used by the Planner, Kit, and Risk screens.

class StepperRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int min;
  final int max;
  const StepperRow({
    super.key,
    required this.label,
    required this.controller,
    this.min = 0,
    required this.max,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(
            tooltip: '$label −',
            icon: const Icon(Icons.remove_circle_outline_rounded),
            onPressed: () {
              final v = (int.tryParse(controller.text) ?? 0) - 1;
              if (v >= min) {
                controller.text = '$v';
              }
            },
          ),
          SizedBox(
            width: 40,
            // TextEditingController is a ValueNotifier — setting
            // controller.text above does fire notifyListeners(), but as
            // a bare StatelessWidget nothing was listening for it, so the
            // displayed digit never repainted even though the underlying
            // value was updating correctly. ValueListenableBuilder is the
            // listener that was missing.
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => Text(
                value.text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(
            tooltip: '$label +',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () {
              final v = (int.tryParse(controller.text) ?? 0) + 1;
              if (v <= max) {
                controller.text = '$v';
              }
            },
          ),
        ],
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const ToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(label),
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
    );
  }
}

/// Says that a model wrote what follows, or is still writing it.
class AiLabel extends StatelessWidget {
  const AiLabel({super.key, this.writing = false});

  final bool writing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = ShongjogTheme.toneInk(context, SemanticTone.info);
    return Container(
      padding: const EdgeInsets.all(ShongjogTheme.space3),
      decoration: ShongjogTheme.toneChip(context, SemanticTone.info),
      child: Row(
        children: [
          writing
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: ink))
              : Icon(Icons.auto_awesome_rounded, color: ink, size: 20),
          const SizedBox(width: ShongjogTheme.space2),
          Expanded(
            child: Text(writing ? l10n.planAiWriting : l10n.planAiWritten,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: ink)),
          ),
        ],
      ),
    );
  }
}

/// Shown when the household exists but cannot be read. No form here: filling
/// one in would be answering everything a second time.
class HomeUnreadable extends StatelessWidget {
  const HomeUnreadable({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShongjogTheme.space5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.planUnreadable,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: ShongjogTheme.space4),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.riskRetry),
            ),
          ],
        ),
      ),
    );
  }
}
