import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'feedback_section.dart' show disputeReasonLabel;
import 'order_screen.dart';
import 'strings.dart';

/// All disputes on the company's bookings (`GET /partner/disputes`), filterable by status.
/// Tapping a dispute opens its order, whose detail carries the dispute and Control's decision;
/// the partner never decides a dispute (that stays with ZANGAR Control).
class DisputesScreen extends StatefulWidget {
  const DisputesScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<DisputesScreen> createState() => _DisputesScreenState();
}

class _DisputesScreenState extends State<DisputesScreen> {
  List<PartnerDisputeItem>? _disputes;
  Object? _error;
  bool _loading = true;
  DisputeStatus? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final disputes = await widget.api.partnerDisputes(status: _filter?.name);
      if (!mounted) return;
      setState(() {
        _disputes = disputes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(PartnerDisputeItem dispute) async {
    final s = Strings.of(context);
    Order? order;
    try {
      final orders = await widget.api.list();
      for (final o in orders) {
        if (o.id == dispute.bookingId) order = o;
      }
    } catch (_) {
      order = null;
    }
    if (!mounted) return;
    if (order == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['actionFailed'])));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order!, api: widget.api)),
    );
    if (mounted) await _load();
  }

  String _statusLabel(Strings s, DisputeStatus status) => switch (status) {
        DisputeStatus.open => s['disputeOpen'],
        DisputeStatus.resolved => s['disputeResolved'],
        DisputeStatus.rejected => s['disputeRejected'],
        DisputeStatus.cancelled => s['disputeCancelled'],
      };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['disputesTitle']),
        actions: [
          IconButton(
            key: const Key('refresh-disputes'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    key: const Key('dispute-filter-all'),
                    label: Text(s['disputeAll']),
                    selected: _filter == null,
                    onSelected: (_) => _setFilter(null),
                  ),
                  const SizedBox(width: ZSpace.xs),
                  for (final status in DisputeStatus.values) ...[
                    FilterChip(
                      key: Key('dispute-filter-${status.name}'),
                      label: Text(_statusLabel(s, status)),
                      selected: _filter == status,
                      onSelected: (_) => _setFilter(status),
                    ),
                    const SizedBox(width: ZSpace.xs),
                  ],
                ],
              ),
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  void _setFilter(DisputeStatus? filter) {
    setState(() => _filter = filter);
    _load();
  }

  Widget _body(Strings s) {
    if (_loading && _disputes == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final error = _error;
    if (error != null && _disputes == null) {
      if (isOfflineError(error)) {
        return ZOfflineState(
          key: const Key('disputes-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return ZErrorState(
        key: const Key('disputes-error'),
        title: s['disputesFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final disputes = _disputes ?? const [];
    if (disputes.isEmpty) {
      return ZEmptyState(
        key: const Key('disputes-empty'),
        title: s['disputesEmptyTitle'],
        message: s['disputesEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: disputes.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          final d = disputes[i];
          return ZCard(
            key: Key('dispute-card-${d.id}'),
            onTap: () => _open(d),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    if (d.orderNumber.isNotEmpty)
                      Text('№ ${d.orderNumber}', style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    Text(d.serviceTitle, style: theme.textTheme.titleMedium),
                    ZStatusBadge(
                      kind: d.status == DisputeStatus.open ? ZStatusKind.danger : ZStatusKind.neutral,
                      label: _statusLabel(s, d.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                Text(disputeReasonLabel(s, d.reason), style: theme.textTheme.titleSmall),
                if (d.description.isNotEmpty) Text(d.description),
                if ((d.resolution ?? '').isNotEmpty) ...[
                  const SizedBox(height: ZSpace.xs),
                  Text(d.resolution!, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                ],
                const SizedBox(height: ZSpace.xs),
                Text(
                  formatWhen(s.lang, d.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
