import 'package:flutter/material.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../emergency/emergency_sheet.dart';
import '../quick_cards/quick_card_detail_screen.dart';
import 'chat_repository.dart';
import 'report_answer.dart';
import 'typewriter_text.dart';

/// A single chat message. User bubbles right-aligned (ocean blue);
/// assistant messages render as source-cited answer CARDS (the Eloquent
/// pattern): the answer text leads, then a provenance footer (source
/// badge + generation-path chip), share/read-aloud actions, and a
/// persistent 999 escape hatch — structured grounding, not chat prose.
class MessageBubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final VoidCallback? onSpeak;

  /// If true, the text animates in with a typewriter effect.
  /// Set to false for messages restored from persistence.
  final bool animate;

  /// Which generation path produced this answer. Rendered as a small chip
  /// on the answer card's provenance row (so the user knows whether cloud,
  /// on-device Gemma, raw corpus, or the canned 999 fallback answered).
  final GenerationPath? path;

  /// Provenance of the grounded chunk behind the answer (e.g. "WHO"), when
  /// known. Rendered as a tinted source badge and included in the shared
  /// SMS body. Null on restored/canned answers.
  final String? source;

  /// Called once when the typewriter animation finishes (or immediately
  /// if animate is false). Used by ChatScreen to mark the _Msg.animate
  /// flag as false so subsequent rebuilds don't re-trigger the animation.
  final VoidCallback? onAnimateComplete;

  /// Shows the 999 row above the answer, for a question about a life in danger.
  final bool urgent;

  /// The part above already offers 999.
  final bool below;

  /// Set when [text] is a first-aid card, word for word.
  final String? cardId;

  /// The earlier question [text] was found for, if it was not this one.
  final String? about;

  /// Other verified texts that match, folded in under this one.
  final List<VerifiedAnswer> others;

  /// Offered when the app has no answer: the way to the first-aid cards.
  final VoidCallback? onCards;

  /// What was asked, to go along when somebody reports an AI answer.
  final String question;

  /// Offered with shelters: the way to the map.
  final VoidCallback? onMap;

  const MessageBubble({
    super.key,
    required this.text,
    required this.isUser,
    this.onSpeak,
    this.animate = false,
    this.path,
    this.source,
    this.onAnimateComplete,
    this.urgent = false,
    this.below = false,
    this.cardId,
    this.about,
    this.others = const [],
    this.onCards,
    this.onMap,
    this.question = '',
  });

  bool get _byAi =>
      path == GenerationPath.cloud || path == GenerationPath.device;

  /// Open the SMS composer with the answer (plus its source line)
  /// prefilled — the same quiet canLaunch/launch pattern as
  /// EmergencyActions.dial. Sharing is a convenience, never a safety
  /// path, so failure stays silent.
  Future<void> _share(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final body = [
      text,
      if (_byAi) l10n.guideAiWrote,
      if (source != null) l10n.answerSourceWith(source!),
    ].join('\n');
    // queryParameters would encode spaces as '+' (form-style), which the
    // Android SMS composer keeps as a literal '+'. Percent-encode instead.
    final uri =
        Uri(scheme: 'sms', query: 'body=${Uri.encodeComponent(body)}');
    try {
      if (await canLaunchUrl(uri)) await launchUrl(uri);
    } catch (_) {
      // No SMS handler available — quietly do nothing.
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    // Verified text says so before it is read; anything else, after.
    final verified = path == GenerationPath.corpus;
    final provenance = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (verified) _PathChip(path: path!, card: cardId != null),
        if (source != null) _SourceChip(source: source!),
        if (path != null && !verified) _PathChip(path: path!),
      ],
    );
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82),
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        // Assistant messages are cards, not bubbles: the app's signature
        // tinted surface + hairline + diffuse shadow (matches every other
        // card in the app). User messages keep the tailed bubble.
        decoration: isUser
            ? BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
              )
            : ShongjogTheme.cardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser && urgent) ...[
              _callRow(context, l10n),
              const SizedBox(height: 10),
            ],
            if (about case final String question) ...[
              Text(l10n.answerAbout(question),
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 10),
            ],
            if (!isUser && verified) ...[
              provenance,
              const SizedBox(height: 10),
            ],
            if (!isUser && _byAi)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(l10n.guideAiWrote,
                    style: Theme.of(context).textTheme.labelMedium),
              ),
            if (!isUser &&
                animate &&
                !MediaQuery.disableAnimationsOf(context))
              TypewriterText(
                text: text,
                style: TextStyle(
                  fontSize: ShongjogTheme.bodyFloor,
                  height: 1.5,
                  color: isDark ? ShongjogTheme.inkDark : ShongjogTheme.ink,
                ),
                onComplete: onAnimateComplete,
              )
            else
              Text(
                text,
                style: TextStyle(
                  fontSize: ShongjogTheme.bodyFloor,
                  height: 1.5,
                  color: isUser ? cs.onPrimary : cs.onSurface,
                ),
              ),
            if (!isUser) ...[
              if (!verified && (source != null || path != null)) ...[
                const SizedBox(height: 10),
                provenance,
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (cardId case final String id) _guide(context, id),
                  TextButton.icon(
                    onPressed: () => _share(context),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(l10n.answerShare),
                  ),
                  if (onSpeak != null)
                    TextButton.icon(
                      onPressed: onSpeak,
                      icon: const Icon(Icons.volume_up_rounded, size: 18),
                      label: Text(l10n.chatReadAloud),
                    ),
                  if (onMap != null)
                    TextButton.icon(
                      onPressed: onMap,
                      icon: const Icon(Icons.map_rounded, size: 18),
                      label: Text(l10n.answerOpenMap),
                    ),
                  if (onCards != null)
                    TextButton.icon(
                      onPressed: onCards,
                      icon: const Icon(Icons.style_rounded, size: 18),
                      label: Text(l10n.chatQuickCards),
                    ),
                  if (_byAi) ReportAnswerButton(text, question: question),
                ],
              ),
              if (!urgent && !below) _callRow(context, l10n),
              if (others.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(l10n.answerOthers,
                    style: Theme.of(context).textTheme.bodyMedium),
                for (final other in others) _other(context, other),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _guide(BuildContext context, String id) => FilledButton.icon(
        onPressed: () => Navigator.push(
            context,
            AppPageRoute<void>(
                builder: (_) => QuickCardDetailScreen(cardId: id))),
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(AppLocalizations.of(context).guideStart),
      );

  Widget _other(BuildContext context, VerifiedAnswer other) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(other.heading,
            style: Theme.of(context).textTheme.titleSmall),
        children: [
          if (other.source case final String source)
            _SourceChip(source: source)
          else
            const _PathChip(path: GenerationPath.corpus, card: true),
          const SizedBox(height: 8),
          Text(other.text, style: Theme.of(context).textTheme.bodyMedium),
          if (other.cardId case final String id) _guide(context, id),
        ],
      );

  /// The emergency sheet, one tap away from every answer.
  Widget _callRow(BuildContext context, AppLocalizations l10n) => InkWell(
      onTap: () => EmergencySheet.show(context),
      borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
      child: Container(
        width: double.infinity,
        alignment: Alignment.centerLeft,
        constraints: const BoxConstraints(minHeight: 48),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration:
            ShongjogTheme.toneChip(context, SemanticTone.danger),
        child: Row(
          children: [
            Icon(
              Icons.call_rounded,
              size: 16,
              color: ShongjogTheme.toneInk(
                  context, SemanticTone.danger),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.chatFallback999,
                style: TextStyle(
                  fontFamily: ShongjogTheme.fontFamily,
                  fontFamilyFallback: ShongjogTheme.fontFallback,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ShongjogTheme.toneInk(
                      context, SemanticTone.danger),
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Tinted source ("Source: …") provenance badge — the verified-source
/// moment on the answer card. Uses the measured toneChip/toneInk pair so
/// the label is readable on its own 15% tint.
class _SourceChip extends StatelessWidget {
  final String source;
  const _SourceChip({required this.source});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShongjogTheme.toneChip(context, SemanticTone.info),
      child: Text(
        AppLocalizations.of(context).answerSourceWith(source),
        style: TextStyle(
          fontFamily: ShongjogTheme.fontFamily,
          fontFamilyFallback: ShongjogTheme.fontFallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ShongjogTheme.toneInk(context, SemanticTone.info),
          height: 1.1,
        ),
      ),
    );
  }
}

class _PathChip extends StatelessWidget {
  final GenerationPath path;

  /// Cards have no source on record, so they are called what they are.
  final bool card;
  const _PathChip({required this.path, this.card = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLight = cs.brightness == Brightness.light;
    Color tint;
    switch (path) {
      case GenerationPath.cloud:
        tint = isLight ? ShongjogTheme.ocean : ShongjogTheme.oceanBright;
        break;
      case GenerationPath.device:
        tint = isLight ? ShongjogTheme.success : ShongjogTheme.successBright;
        break;
      case GenerationPath.corpus:
        tint = cs.onSurfaceVariant;
        break;
      case GenerationPath.canned:
        tint = isLight ? ShongjogTheme.alert : ShongjogTheme.alertBright;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: isLight ? 0.12 : 0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        card
            ? AppLocalizations.of(context).answerCardLabel
            : path.label(context),
        style: TextStyle(
          fontFamily: ShongjogTheme.fontFamily,
          fontFamilyFallback: ShongjogTheme.fontFallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: tint,
          height: 1.1,
        ),
      ),
    );
  }
}
