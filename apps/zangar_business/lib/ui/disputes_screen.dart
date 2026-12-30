import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'biz_kit.dart';
import 'dispute_detail_screen.dart';
import 'dispute_labels.dart' show disputeReasonLabel;
import 'strings.dart';
import '../realtime/live_reload.dart';

/// All disputes on the company's bookings (`GET /partner/disputes`), filterable by status.
/// Tapping a dispute opens its order, whose detail carries the dispute and Control's decision;
/// the partner never decides a dispute (that stays with ZANGAR Control).
class DisputesScreen extends StatefulWidget {
  const DisputesScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<DisputesScreen> createState() => _DisputesScreenState();
}

class _DisputesScreenState extends State<DisputesScreen> with LiveReload<DisputesScreen> {
  List<PartnerDisputeItem>? _disputes;
  Object? _error;
  bool _loading = true;
  DisputeStatus? _filter;
  String _query = '';
  Map<DisputeStatus, int>? _counts;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.chat};

  @override
  Future<void> liveReload() => _load();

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
    final filter = _filter;
    try {
      final disputes = await widget.api.partnerDisputes(status: filter?.name);
      // Chip counts (ref 31) come from one unfiltered read, best-effort: the
      // list itself stays server-filtered as before.
      Map<DisputeStatus, int>? counts;
      try {
        final all = _filter == null ? disputes : await widget.api.partnerDisputes();
        counts = {for (final status in DisputeStatus.values) status: all.where((d) => d.status == status).length};
      } catch (_) {
        counts = null;
      }
      if (!mounted || filter != _filter) return;
      setState(() {
        _disputes = disputes;
        _counts = counts;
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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DisputeDetailScreen(
          api: widget.api,
          bookingId: dispute.bookingId,
          disputeId: dispute.id,
          orderNumber: dispute.orderNumber,
          serviceTitle: dispute.serviceTitle,
          reason: dispute.reason,
          description: dispute.description,
          status: dispute.status,
          resolution: dispute.resolution,
          createdAt: dispute.createdAt,
          resolvedAt: dispute.resolvedAt,
        ),
      ),
    );
    if (mounted) await _load();
  }

  String _statusLabel(Strings s, DisputeStatus status) => switch (status) {
        DisputeStatus.open => s['disputeOpenShort'],
        DisputeStatus.resolved => s['disputeResolvedShort'],
        DisputeStatus.rejected => s['disputeRejectedShort'],
        DisputeStatus.cancelled => s['disputeCancelledShort'],
      };

  Widget _chip(Strings s, {required Key key, required String label, required bool selected, required VoidCallback onTap, int? count}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.sm),
      child: Material(
        color: selected ? BizColors.brand : colors.card,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : colors.ink, fontWeight: FontWeight.w700)),
              if (count != null) ...[
                const SizedBox(width: ZSpace.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: 0.28) : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                  child: Text('$count', style: theme.textTheme.bodySmall?.copyWith(color: selected ? Colors.white : colors.muted, fontWeight: FontWeight.w700)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final colors = ZangarColors.of(context);
    final total = _counts?.values.fold<int>(0, (a, b) => a + b);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['disputesTitle']),
        subtitle: s['disputesSubtitle'],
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
            child: TextField(
              key: const Key('dispute-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.card,
                prefixIcon: Icon(Icons.search, color: colors.muted),
                hintText: s['disputesSearchHint'],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: colors.outline.withValues(alpha: 0.5))),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip(s, key: const Key('dispute-filter-all'), label: s['disputeAll'], selected: _filter == null, count: total, onTap: () => _setFilter(null)),
                  for (final status in DisputeStatus.values)
                    _chip(s, key: Key('dispute-filter-${status.name}'), label: _statusLabel(s, status), selected: _filter == status, count: _counts?[status], onTap: () => _setFilter(status)),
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
    final all = _disputes ?? const [];
    if (all.isEmpty && _query.isEmpty) {
      return ZEmptyState(
        key: const Key('disputes-empty'),
        title: s['disputesEmptyTitle'],
        message: s['disputesEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    // Client-side search over the fetched list (orders pattern): order number,
    // service, description and the localized reason. The partner contract has
    // no customer name or DSP number, so neither is searched or shown.
    final disputes = _query.isEmpty
        ? all
        : [
            for (final d in all)
              if (d.orderNumber.toLowerCase().contains(_query.toLowerCase()) ||
                  d.serviceTitle.toLowerCase().contains(_query.toLowerCase()) ||
                  d.description.toLowerCase().contains(_query.toLowerCase()) ||
                  disputeReasonLabel(s, d.reason).toLowerCase().contains(_query.toLowerCase()))
                d,
          ];
    if (disputes.isEmpty) {
      return ZEmptyState(
        key: const Key('disputes-search-empty'),
        title: s['disputesSearchEmpty'],
        message: s['disputesEmptyBody'],
        actionLabel: s['clearSearch'],
        onAction: () {
          _searchController.clear();
          setState(() => _query = '');
        },
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: disputes.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) => _card(s, disputes[i]),
      ),
    );
  }

  Widget _card(Strings s, PartnerDisputeItem d) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, Color tint, Color fg) = switch (d.status) {
      DisputeStatus.open => (Icons.chat_bubble_outline, dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface, BizColors.danger),
      DisputeStatus.resolved => (Icons.check_circle_outline, dark ? const Color(0xFF123524) : BizColors.successSurface, BizColors.successStrong),
      DisputeStatus.rejected => (Icons.highlight_off_outlined, dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface, BizColors.danger),
      DisputeStatus.cancelled => (Icons.info_outline, colors.skeleton, colors.muted),
    };
    return BizCard(
      key: Key('dispute-card-${d.id}'),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => _open(d),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.serviceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (d.orderNumber.isNotEmpty)
                  Text('${s['orderWord']} №${d.orderNumber}', style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                const SizedBox(height: ZSpace.xs),
                Text(disputeReasonLabel(s, d.reason), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (d.description.isNotEmpty) Text(d.description, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                if ((d.resolution ?? '').isNotEmpty) ...[
                  const SizedBox(height: ZSpace.xs),
                  Text(d.resolution!, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                key: Key('dispute-status-${d.id}'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(999)),
                child: Text(_statusLabel(s, d.status), style: theme.textTheme.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: ZSpace.xs),
              Text(formatDayTime(s, d.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
            ],
          ),
          const SizedBox(width: 2),
          const Padding(padding: EdgeInsets.only(top: 24), child: Icon(Icons.chevron_right, color: BizColors.brand)),
        ],
      ),
        ),
      ),
    );
  }
}
