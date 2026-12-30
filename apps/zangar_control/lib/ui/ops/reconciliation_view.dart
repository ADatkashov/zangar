import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';
import '../../realtime/live.dart';

/// Reconciliation of direct payments from the statements of the parties (no bank data exists).
class ReconciliationView extends StatefulWidget {
  const ReconciliationView({super.key, required this.api, this.onPayments, this.onReturns});
  final FinanceApi api;

  /// Opens the payments filtered by status.
  final ValueChanged<String>? onPayments;

  /// Opens the manual returns filtered by state.
  final ValueChanged<String>? onReturns;

  @override
  State<ReconciliationView> createState() => _ReconciliationViewState();
}

class _ReconciliationViewState extends State<ReconciliationView> {
  late Future<Reconciliation> _data = widget.api.reconciliation();

  Future<void> _reload() async {
    setState(() { _data = widget.api.reconciliation(); });
    try {
      await _data;
    } on Object {
      // shown by the builder
    }
  }

  Future<void> _refreshLive() => silently(widget.api.reconciliation, (data) {
    if (mounted) setState(() { _data = SynchronousFuture(data); });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.finance, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final l = Loc.of(context);
    final s = Strings.of(context);
    return FutureBuilder<Reconciliation>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return ListView(padding: const EdgeInsets.all(ZSpace.md), children: const [ZSkeleton(height: 160)]);
        }
        final r = snap.data;
        if (r == null) {
          return ZStateView(
            key: const Key('rec-error'),
            icon: Icons.error_outline,
            title: l['op.failed'],
            message: failureText(l, snap.error!),
            actionLabel: l['retry'],
            onAction: _reload,
          );
        }
        Widget card(String key, String title, List<(String, String)> facts, {VoidCallback? open}) => OpsCard(
          key: Key(key),
          title: title,
          children: [
            for (final (label, value) in facts) opsFact(context, label, value),
            if (open != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(key: Key('$key-open'), onPressed: open, child: Text(l['pay.rec.open'])),
              ),
          ],
        );
        (String, String) count(int n) => (l['pay.rec.count'], '$n');
        (String, String) amount(int n) => (l['pay.rec.amount'], formatTenge(n));
        VoidCallback? payments(String status) => widget.onPayments == null ? null : () => widget.onPayments!(status);
        VoidCallback? returns(String state) => widget.onReturns == null ? null : () => widget.onReturns!(state);
        final oldest = r.awaitingOldestAt;
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            key: const Key('rec-view'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Text(
                l['pay.rec.note'],
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
              ),
              const SizedBox(height: ZSpace.sm),
              OpsColumns(
                children: [
                  card('rec-awaiting', l['pay.rec.awaiting'], [
                    count(r.awaitingCount),
                    amount(r.awaitingTenge),
                    if (oldest != null) (l['pay.rec.oldest'], formatWhen(s.lang, oldest.toLocal())),
                  ], open: payments('processing')),
                  card('rec-received', l['pay.rec.received'], [
                    count(r.receivedCount),
                    amount(r.receivedTenge),
                    (l['pay.rec.byBusiness'], '${r.receivedByBusiness}'),
                    (l['pay.rec.bySpecialist'], '${r.receivedBySpecialist}'),
                  ], open: payments('succeeded')),
                  card('rec-unpaid', l['pay.rec.unpaid'], [count(r.unpaidCompleted)]),
                  card('rec-rejected', l['pay.rec.rejected'], [count(r.rejectedCount)]),
                  card('rec-returns-requested', l['pay.rec.returnsRequested'], [
                    count(r.returnsRequestedCount),
                    amount(r.returnsRequestedTenge),
                  ], open: returns('requested')),
                  card('rec-returns-sent', l['pay.rec.returnsSent'], [
                    count(r.returnsSentCount),
                    amount(r.returnsSentTenge),
                  ], open: returns('sent')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
