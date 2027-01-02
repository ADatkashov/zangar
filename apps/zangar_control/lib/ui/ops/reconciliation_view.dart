import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../wired/failure.dart';
import '../finance_v31.dart';
import '../table/table_kit.dart' show wideTable;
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
    setState(() {
      _data = widget.api.reconciliation();
    });
    try {
      await _data;
    } on Object {
      // shown by the builder
    }
  }

  Future<void> _refreshLive() => silently(widget.api.reconciliation, (data) {
    if (mounted) {
      setState(() {
        _data = SynchronousFuture(data);
      });
    }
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
        VoidCallback? payments(String status) => widget.onPayments == null ? null : () => widget.onPayments!(status);
        VoidCallback? returns(String state) => widget.onReturns == null ? null : () => widget.onReturns!(state);
        final oldest = r.awaitingOldestAt;
        // Null where the report has no such figure: the completed-without-payment and rejected counters carry no sum.
        final lines =
            <({String key, String label, String? sub, int count, int? tenge, DateTime? since, VoidCallback? open})>[
              (
                key: 'rec-unpaid',
                label: l['pay.rec.unpaid'],
                sub: null,
                count: r.unpaidCompleted,
                tenge: null,
                since: null,
                open: null,
              ),
              (
                key: 'rec-awaiting',
                label: l['pay.rec.awaiting'],
                sub: null,
                count: r.awaitingCount,
                tenge: r.awaitingTenge,
                since: oldest,
                open: payments('processing'),
              ),
              (
                key: 'rec-received',
                label: l['pay.rec.received'],
                sub:
                    '${l['pay.rec.byBusiness']}: ${r.receivedByBusiness} · ${l['pay.rec.bySpecialist']}: ${r.receivedBySpecialist}',
                count: r.receivedCount,
                tenge: r.receivedTenge,
                since: null,
                open: payments('succeeded'),
              ),
              (
                key: 'rec-rejected',
                label: l['pay.rec.rejected'],
                sub: null,
                count: r.rejectedCount,
                tenge: null,
                since: null,
                open: null,
              ),
              (
                key: 'rec-returns-requested',
                label: l['pay.rec.returnsRequested'],
                sub: null,
                count: r.returnsRequestedCount,
                tenge: r.returnsRequestedTenge,
                since: null,
                open: returns('requested'),
              ),
              (
                key: 'rec-returns-sent',
                label: l['pay.rec.returnsSent'],
                sub: null,
                count: r.returnsSentCount,
                tenge: r.returnsSentTenge,
                since: null,
                open: returns('sent'),
              ),
            ];
        String sum(int? tenge) => tenge == null ? '—' : formatTenge(tenge);
        String since(DateTime? at) => at == null ? '—' : formatWhen(s.lang, at.toLocal());
        Widget open(String key, VoidCallback? action) => action == null
            ? const SizedBox.shrink()
            : TextButton(key: Key('$key-open'), onPressed: action, child: Text(l['pay.rec.open']));
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            key: const Key('rec-view'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(v31Gutter(context)),
            children: [
              Text(l['pay.rec.note'], style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) => wideTable(context, c.maxWidth)
                    ? V31Table(
                        columns: [
                          V31Column(l['pay.v31.metric'], flex: 5),
                          V31Column(l['pay.rec.count'], width: 130),
                          V31Column(l['pay.rec.amount'], width: 150, end: true),
                          V31Column(l['pay.rec.oldest'], width: 160),
                          const V31Column('', width: 120),
                        ],
                        rows: [
                          for (final line in lines)
                            V31Row(
                              key: Key(line.key),
                              cells: [
                                V31Cell(line.label, sub: line.sub),
                                V31Cell('${line.count}'),
                                V31Cell(sum(line.tenge)),
                                V31Cell(since(line.since)),
                                open(line.key, line.open),
                              ],
                            ),
                        ],
                      )
                    : Column(
                        children: [
                          for (final line in lines)
                            V31ListCard(
                              key: Key(line.key),
                              title: line.label,
                              trailing: '${line.count}',
                              lines: [
                                if (line.tenge != null) '${l['pay.rec.amount']}: ${sum(line.tenge)}',
                                if (line.since != null) '${l['pay.rec.oldest']}: ${since(line.since)}',
                                line.sub ?? '',
                              ],
                              tag: line.open == null ? null : open(line.key, line.open),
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
