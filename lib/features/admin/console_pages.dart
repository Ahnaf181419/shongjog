import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/admin_broadcast_service.dart';
import '../../core/answer_report_service.dart';
import '../../core/audit_log.dart';
import '../../core/bangla_numerals.dart';
import '../../core/cloud_write.dart';
import '../../l10n/app_localizations.dart';
import '../profile/districts_loader.dart';
import 'admin_widgets.dart';

/// Null when the decision was saved, else what to tell the admin.
String? decisionProblem(AppLocalizations l10n, WriteResult result) =>
    switch (result) {
      WriteResult.sent => null,
      WriteResult.queued => l10n.consoleDecisionQueued,
      WriteResult.failed => l10n.consoleDecisionFailed,
    };

/// A list that comes from the server, with its waiting, empty and failed
/// states.
class _LiveList<T> extends StatefulWidget {
  const _LiveList({
    required this.source,
    required this.icon,
    required this.empty,
    required this.item,
  });

  final Stream<List<T>> Function() source;
  final IconData icon;
  final String empty;
  final Widget Function(T) item;

  @override
  State<_LiveList<T>> createState() => _LiveListState<T>();
}

class _LiveListState<T> extends State<_LiveList<T>> {
  late final Stream<List<T>> _items = _open();

  Stream<List<T>> _open() {
    try {
      return widget.source();
    } catch (e) {
      return Stream.error(e); // no Firebase app
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _items,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return AdminEmptyState(
                icon: Icons.cloud_off_rounded,
                message: AppLocalizations.of(context).consoleLoadFailed);
          }
          final items = snapshot.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return AdminEmptyState(icon: widget.icon, message: widget.empty);
          }
          return AppList(children: [for (final i in items) widget.item(i)]);
        },
      );
}

/// Who did what in this console, newest first. Nobody can change it.
class AdminAuditPage extends StatelessWidget {
  const AdminAuditPage({super.key, this.log});

  /// Injectable for tests; the app uses the shared [auditLog].
  final AuditLog? log;

  static String _did(AppLocalizations l10n, AuditAction? action) =>
      switch (action) {
        AuditAction.broadcast => l10n.consoleDidBroadcast,
        AuditAction.campaignApproved => l10n.consoleDidCampaignApprove,
        AuditAction.campaignRejected => l10n.consoleDidCampaignReject,
        AuditAction.reportApproved => l10n.consoleDidReportApprove,
        AuditAction.reportRejected => l10n.consoleDidReportReject,
        AuditAction.answerReviewed => l10n.consoleDidAnswer,
        AuditAction.export => l10n.consoleDidExport,
        AuditAction.roleGranted => l10n.consoleDidRoleGrant,
        AuditAction.roleRevoked => l10n.consoleDidRoleRevoke,
        null => l10n.consoleLogUnknown,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AdminScaffold(
      title: l10n.consoleLogTitle,
      body: _LiveList<AuditEntry>(
        source: (log ?? auditLog).latest,
        icon: Icons.history_rounded,
        empty: l10n.consoleLogEmpty,
        item: (e) => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_did(l10n, e.action), style: text.titleMedium),
              Text(
                  [
                    if (e.actor.isNotEmpty) e.actor,
                    if (e.at case final at?) timeAgo(l10n, at),
                  ].join(' · '),
                  style: text.bodySmall),
              Text([e.target, if (e.detail.isNotEmpty) e.detail].join(' · '),
                  style: text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// AI answers that people reported as wrong or harmful.
class AdminAnswerReportsPage extends StatelessWidget {
  const AdminAnswerReportsPage({super.key, this.service});

  /// Injectable for tests; the app uses the shared [answerReportService].
  final AnswerReportService? service;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final reports = service ?? answerReportService;
    return AdminScaffold(
      title: l10n.consoleAnswersTitle,
      body: _LiveList<AnswerReport>(
        source: reports.latest,
        icon: Icons.rate_review_rounded,
        empty: l10n.consoleAnswersEmpty,
        item: (r) => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(
                  switch (r.reason) {
                    'wrong' => l10n.consoleReasonWrong,
                    'dangerous' => l10n.consoleReasonDangerous,
                    'offensive' => l10n.consoleReasonOffensive,
                    _ => l10n.consoleReasonOther,
                  },
                  style: text.titleMedium),
              if (r.at case final at?)
                Text(timeAgo(l10n, at), style: text.bodySmall),
              Text(l10n.consoleAnswerQuestion(r.question),
                  style: text.bodyMedium),
              Text(l10n.consoleAnswerText(r.answer), style: text.bodyMedium),
              if (r.reviewedAt case final at?)
                Text(l10n.consoleReviewedWhen(timeAgo(l10n, at.toLocal())),
                    style: text.bodySmall)
              else
                TextButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final problem = decisionProblem(
                        l10n, await reports.markReviewed(r.id));
                    if (problem == null) return;
                    messenger.showSnackBar(SnackBar(content: Text(problem)));
                  },
                  child: Text(l10n.consoleAnswerReviewed),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who reviewed something and when. The name comes from the admin log: the
/// document itself does not hold it, because its owner can read that.
class ReviewedLine extends StatefulWidget {
  const ReviewedLine({super.key, required this.id, required this.at, this.log});

  final String id;
  final DateTime at;
  final AuditLog? log;

  @override
  State<ReviewedLine> createState() => _ReviewedLineState();
}

class _ReviewedLineState extends State<ReviewedLine> {
  late final _who = (widget.log ?? auditLog).reviewer(widget.id, widget.at);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final when = timeAgo(l10n, widget.at.toLocal());
    return FutureBuilder(
      future: _who,
      builder: (context, snapshot) => Text(
        switch (snapshot.data) {
          null => l10n.consoleReviewedWhen(when),
          final who => l10n.consoleReviewedBy(who, when),
        },
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

/// How many phones a broadcast reached. [round] changes when the admin asks
/// to count again.
class ReachLine extends StatefulWidget {
  const ReachLine(this.id, {super.key, required this.service, this.round = 0});

  final String id;
  final AdminBroadcastService service;
  final int round;

  @override
  State<ReachLine> createState() => _ReachLineState();
}

class _ReachLineState extends State<ReachLine> {
  late var _reach = widget.service.reach(widget.id);

  @override
  void didUpdateWidget(ReachLine old) {
    super.didUpdateWidget(old);
    if (old.round != widget.round) _reach = widget.service.reach(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String n(int v) => numberForLocale(v, l10n.localeName);
    return FutureBuilder(
      future: _reach,
      builder: (context, snapshot) => Text(
        snapshot.connectionState != ConnectionState.done
            ? '…'
            : switch (snapshot.data) {
                null => l10n.consoleReachUnknown,
                final r => l10n.consoleReach(n(r.delivered), n(r.seen)),
              },
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

/// Which districts a broadcast is for. Pops with their English names, as
/// saved places store them.
class AreaPickerPage extends StatefulWidget {
  const AreaPickerPage(this.chosen, {super.key});

  final List<String> chosen;

  @override
  State<AreaPickerPage> createState() => _AreaPickerPageState();
}

class _AreaPickerPageState extends State<AreaPickerPage> {
  late final _chosen = {...widget.chosen};
  List<(String, List<(String en, String local)>)>? _divisions;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load(AppLocalizations.of(context).localeName);
  }

  Future<void> _load(String locale) async {
    final en = (await loadDistricts('en')).values.toList();
    final local = (await loadDistricts(locale)).entries.toList();
    if (!mounted) return;
    setState(() => _divisions = [
          for (final (i, division) in local.indexed)
            (
              division.key,
              [
                for (final (j, name) in division.value.indexed)
                  (en[i][j], name),
              ],
            ),
        ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final divisions = _divisions;
    return AdminScaffold(
      title: l10n.consoleAreasPick,
      actions: [
        TextButton(
          // The theme's buttons are as wide as they can be.
          style: ShongjogTheme.dialogAction(),
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.pop(context, _chosen.toList()..sort()),
          child: Text(l10n.save),
        ),
      ],
      body: divisions == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(children: [
              for (final (division, districts) in divisions)
                ExpansionTile(
                  leading: Checkbox(
                    tristate: true,
                    semanticLabel: division,
                    value: switch (
                        districts.where((d) => _chosen.contains(d.$1)).length) {
                      0 => false,
                      final n when n == districts.length => true,
                      _ => null,
                    },
                    onChanged: (_) => setState(() {
                      final all = districts.map((d) => d.$1);
                      _chosen.containsAll(all)
                          ? _chosen.removeAll(all)
                          : _chosen.addAll(all);
                    }),
                  ),
                  title: Text(division,
                      style: Theme.of(context).textTheme.titleMedium),
                  children: [
                    for (final (en, name) in districts)
                      CheckboxListTile(
                        title: Text(name),
                        value: _chosen.contains(en),
                        onChanged: (on) => setState(() =>
                            on! ? _chosen.add(en) : _chosen.remove(en)),
                      ),
                  ],
                ),
            ]),
    );
  }
}
