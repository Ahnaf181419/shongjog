import 'dart:async';

import 'package:flutter/material.dart';

import '../core/bangla_numerals.dart';
import '../core/haptics.dart';
import '../features/emergency/emergency_sheet.dart';
import '../l10n/app_localizations.dart';
import 'theme.dart';

/// The shared building blocks. New screens are made of these, so a card, a
/// row or a result looks and presses the same everywhere.

/// The one card surface. With [onTap] it is a button: it gives a little under
/// the finger, ticks, and TalkBack reads [semanticsLabel] as one node.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.semanticsLabel,
    this.color,
    this.padding = const EdgeInsets.all(ShongjogTheme.space4),
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  /// Solid fill for the few cards that are actions in their own right.
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _down = false;

  void _tap() {
    unawaited(HapticService.lightTap());
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final decoration = widget.color == null
        ? ShongjogTheme.cardDecoration(context)
        : BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
          );
    final content = Padding(padding: widget.padding, child: widget.child);
    if (widget.onTap == null) {
      return DecoratedBox(decoration: decoration, child: content);
    }
    final calm = MediaQuery.of(context).disableAnimations;
    final button = AnimatedScale(
      scale: _down && !calm ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: ShongjogTheme.curveStandard,
      child: DecoratedBox(
        decoration: decoration,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
            onHighlightChanged: (down) => setState(() => _down = down),
            onTap: _tap,
            child: content,
          ),
        ),
      ),
    );
    if (widget.semanticsLabel == null) {
      return MergeSemantics(child: Semantics(button: true, child: button));
    }
    // Semantics.onTap serves TalkBack, the InkWell serves fingers.
    return Semantics(
      button: true,
      enabled: true,
      label: widget.semanticsLabel,
      onTap: _tap,
      child: ExcludeSemantics(child: button),
    );
  }
}

/// A row that goes somewhere: icon, what it is, what it is for.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tone = SemanticTone.info,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final SemanticTone tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      semanticsLabel: '$title — $subtitle',
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: ShongjogTheme.toneChip(context, tone),
            child: Icon(icon, color: ShongjogTheme.toneInk(context, tone)),
          ),
          const SizedBox(width: ShongjogTheme.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                Text(subtitle, style: text.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: ShongjogTheme.bodySecondary(context)),
        ],
      ),
    );
  }
}

/// Names a group of rows or fields. TalkBack can jump between these.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: ShongjogTheme.space2),
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.labelMedium),
        ),
      );
}

/// A list of [children] with the standard gap and margins.
class AppList extends StatelessWidget {
  const AppList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(ShongjogTheme.space4,
            ShongjogTheme.space2, ShongjogTheme.space4, ShongjogTheme.space5),
        itemCount: children.length,
        separatorBuilder: (_, i) => SizedBox(
            // A label belongs to what follows it, not to what came before.
            height: children[i + 1] is SectionLabel
                ? ShongjogTheme.space5
                : children[i] is SectionLabel
                    ? 0
                    : ShongjogTheme.space3),
        itemBuilder: (_, i) => children[i],
      );
}

/// What an AI tool answered, with "again" and "done".
class ResultView extends StatelessWidget {
  const ResultView({
    super.key,
    this.heading,
    this.header,
    required this.body,
    required this.retryLabel,
    required this.doneLabel,
    required this.onRetry,
  });

  /// Says that a model wrote this.
  final String? heading;

  /// Shown instead of [heading], such as a score.
  final Widget? header;
  final String body;
  final String retryLabel;
  final String doneLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = ShongjogTheme.toneInk(context, SemanticTone.info);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          if (heading != null)
            Container(
              padding: const EdgeInsets.all(ShongjogTheme.space3),
              decoration: ShongjogTheme.toneChip(context, SemanticTone.info),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: ink, size: 20),
                  const SizedBox(width: ShongjogTheme.space2),
                  Expanded(
                    child: Text(heading!,
                        style: text.titleMedium?.copyWith(color: ink)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: ShongjogTheme.space4),
          Text(body, style: text.bodyMedium?.copyWith(height: 1.6)),
          const SizedBox(height: ShongjogTheme.space5),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(retryLabel),
                ),
              ),
              const SizedBox(width: ShongjogTheme.space3),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(doneLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "3 minutes ago" in the reader's language and digits; a date after a day.
String timeAgo(AppLocalizations l10n, DateTime then, {DateTime? now}) {
  String n(int v) => numberForLocale(v, l10n.localeName);
  final passed = (now ?? DateTime.now()).difference(then);
  if (passed.inMinutes < 1) return l10n.justNow;
  if (passed.inMinutes < 60) return l10n.minutesAgo(n(passed.inMinutes));
  if (passed.inHours < 24) return l10n.hoursAgo(n(passed.inHours));
  return '${n(then.day)}/${n(then.month)}/${n(then.year)}';
}

/// The 999 button in the app bar of every tab but Home, which has its own.
class CallAction extends StatelessWidget {
  const CallAction({super.key});

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).chatEmergencyCall;
    return IconButton(
      tooltip: label,
      icon: Icon(Icons.call_rounded,
          semanticLabel: label, color: Theme.of(context).colorScheme.error),
      onPressed: () => EmergencySheet.show(context),
    );
  }
}

/// A tick that settles into place: something that matters really happened.
/// Still when the phone has animations turned off.
class DoneTick extends StatelessWidget {
  const DoneTick({super.key, required this.color, this.size = 28});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ShongjogTheme.durSlow,
        curve: Curves.easeOutBack,
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Icon(Icons.check_circle_rounded, color: color, size: size),
      );
}
