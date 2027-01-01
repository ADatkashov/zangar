import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'dispute_detail_screen.dart';
import 'dispute_labels.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';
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
      if (!mounted || filter != _filter) return;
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

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    OutlineInputBorder plain(Color color) => OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide(color: color));
    return V31Page(
      title: s['disputesTitle'],
      backLabel: s['back'],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 0),
            child: TextField(
              key: const Key('dispute-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                filled: true,
                fillColor: z.surfaceAlt,
                prefixIcon: Icon(Icons.search, color: z.inkMuted),
                hintText: s['disputesSearchHint'],
                border: plain(Colors.transparent),
                enabledBorder: plain(Colors.transparent),
              ),
            ),
          ),
          // One scrollable row: wrapping chips would take the screen away from the list at large text.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(v31Gutter, 12, v31Gutter, 4),
            child: Row(
              children: [
                _chip(context, key: const Key('dispute-filter-all'), label: s['disputeAll'], status: null),
                for (final status in DisputeStatus.values)
                  _chip(context, key: Key('dispute-filter-${status.name}'), label: s['disputeFilter_${status.name}'], status: status),
              ],
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, {required Key key, required String label, required DisputeStatus? status}) {
    final z = ZV31.of(context);
    final selected = _filter == status;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        key: key,
        label: Text(label),
        showCheckmark: false,
        selected: selected,
        selectedColor: z.primarySoft,
        backgroundColor: z.surface,
        labelStyle: ZV31Text.captionStrong.copyWith(color: selected ? z.onPrimarySoft : z.ink),
        side: BorderSide(color: selected ? z.primary : z.controlBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusChip)),
        onSelected: (_) => _setFilter(status),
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
        return BizOfflineState(
          key: const Key('disputes-offline'),
          title: s['offlineTitle'],
          message: s['offlineStateBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return BizErrorState(
        key: const Key('disputes-error'),
        title: s['disputesFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _disputes ?? const [];
    if (all.isEmpty && _query.isEmpty) {
      return BizEmptyState(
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
      return BizEmptyState(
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
      key: const Key('refresh-disputes'),
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 24),
        itemCount: disputes.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) => _row(s, disputes[i]),
      ),
    );
  }

  Widget _row(Strings s, PartnerDisputeItem d) => ZV31ListRow(
    key: Key('dispute-card-${d.id}'),
    title: [if (d.orderNumber.isNotEmpty) '№${d.orderNumber}', if (d.serviceTitle.isNotEmpty) d.serviceTitle else disputeReasonLabel(s, d.reason)].join(' · '),
    subtitle: '${disputeStatusLabel(s, d.status)} · ${MaterialLocalizations.of(context).formatShortMonthDay(d.createdAt)}',
    leading: V31Tile(
      key: Key('dispute-status-${d.id}'),
      switch (d.status) {
        DisputeStatus.open => Icons.verified_user_outlined,
        DisputeStatus.resolved => Icons.check,
        DisputeStatus.rejected => Icons.close,
        DisputeStatus.cancelled => Icons.info_outline,
      },
    ),
    onTap: () => _open(d),
  );
}
