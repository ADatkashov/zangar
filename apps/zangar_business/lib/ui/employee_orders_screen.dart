import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'order_screen.dart';
import 'biz_chrome.dart';
import 'employee_order_card.dart';
import 'strings.dart';
import 'specialist_presentation.dart';
import 'employee_card.dart';
import '../realtime/live_reload.dart';

enum _OrdersTab { all, active, completed, cancelled }

/// The orders of one specialist (ref 54): violet header, identity card with the real
/// order count and published rating, tab chips with counts, and order cards carrying the
/// partner-contract price when present. Orders are read from the partner list and
/// filtered by `specialistId`; the rating comes from the same stats endpoint as the profile.
class EmployeeOrdersScreen extends StatefulWidget {
  const EmployeeOrdersScreen({super.key, required this.api, required this.specialist, this.embedded = false});

  /// Inside the profile «Заказы» tab: no header or identity card, the host scrolls.
  final bool embedded;

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeOrdersScreen> createState() => _EmployeeOrdersScreenState();
}

class _EmployeeOrdersScreenState extends State<EmployeeOrdersScreen> with LiveReload<EmployeeOrdersScreen> {
  List<Order>? _orders;
  SpecialistStats? _stats;
  Object? _error;
  bool _loading = true;
  _OrdersTab _tab = _OrdersTab.all;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review};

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
    try {
      final all = await widget.api.list();
      SpecialistStats? stats;
      try {
        stats = await widget.api.specialistStats(widget.specialist.id);
      } catch (_) {
        // best-effort: the identity card shows an em dash for the rating
      }
      if (!mounted) return;
      setState(() {
        _orders = [
          for (final order in all)
            if (order.specialistId == widget.specialist.id) order,
        ];
        _stats = stats;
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

  bool _in(_OrdersTab tab, Order order) => switch (tab) {
    _OrdersTab.all => true,
    _OrdersTab.active => order.isOpen,
    _OrdersTab.completed => order.status == OrderStatus.completed,
    // The reference has no separate "declined" tab: a declined request is shown as cancelled.
    _OrdersTab.cancelled => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined,
  };

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (widget.embedded) return _body(s);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['employeeOrders']),
        actions: [
          IconButton(
            key: const Key('employee-orders-refresh'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  /// Identity card (ref 54): initials avatar (no photo API), name, specialty, activity
  /// pill, then the real total order count and published rating from the server stats.
  Widget _identityCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final rating = _stats?.ratingAvg == null
        ? '—'
        : ratingText(s.lang, _stats!.ratingAvg!);
    Widget statColumn(IconData icon, Color iconColor, String value, String label, Key key) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(height: ZSpace.xs),
        Text(
          value,
          key: key,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: EmployeeCard(
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? BizColors.brandSurfaceDark
                  : BizColors.brandSurface,
              child: Text(
                specialistInitials(widget.specialist.name),
                style: theme.textTheme.titleLarge?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.specialist.name,
                    key: const Key('employee-orders-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (widget.specialist.specialtyFor(s.lang) != null)
                    Text(
                      widget.specialist.specialtyFor(s.lang)!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                  const SizedBox(height: ZSpace.xs),
                  StatusMarker(
                    kind: widget.specialist.active ? ZStatusKind.success : ZStatusKind.declined,
                    label: widget.specialist.active ? s['employeeActive'] : s['inactive'],
                  ),
                ],
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            statColumn(
              Icons.calendar_month_outlined,
              BizColors.brand,
              _orders == null ? '—' : '${_orders!.length}',
              s['employeeOrdersCountLabel'],
              const Key('employee-orders-count'),
            ),
            const SizedBox(width: ZSpace.sm),
            Container(width: 1, height: 44, color: Theme.of(context).dividerColor),
            const SizedBox(width: ZSpace.sm),
            statColumn(
              Icons.star_outline,
              const Color(0xFFF59E0B),
              rating,
              s['employeeRatingLabel'],
              const Key('employee-orders-rating'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(Strings s) {
    final all = _orders ?? const <Order>[];
    final shown = [
      for (final order in all)
        if (_in(_tab, order)) order,
    ]..sort((a, b) => b.slot.compareTo(a.slot));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.embedded ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (!widget.embedded) _identityCard(s),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(widget.embedded ? 0 : ZSpace.md, ZSpace.md, widget.embedded ? 0 : ZSpace.md, 0),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
            children: [
              for (final tab in _OrdersTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.xs),
                  child: ChoiceChip(
                    key: Key('employee-orders-tab-${tab.name}'),
                    labelPadding: EdgeInsets.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: const StadiumBorder(),
                    label: Text('${_tabLabel(s, tab)} (${all.where((order) => _in(tab, order)).length})', style: TextStyle(fontSize: 13, color: _tab == tab ? Colors.white : null, fontWeight: _tab == tab ? FontWeight.w700 : null)),
                    selectedColor: ZangarColors.of(context).primary,
                    showCheckmark: false,
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
                ),
            ],
          )),
        ),
        if (widget.embedded) _listBody(s, shown) else Expanded(child: _listBody(s, shown)),
      ],
    );
  }

  Widget _listBody(Strings s, List<Order> shown) {
    if (_loading && _orders == null) {
      return ListView(
        shrinkWrap: widget.embedded,
        physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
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
    if (_error != null && _orders == null) {
      return ZErrorState(
        key: const Key('employee-orders-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (shown.isEmpty) {
      return ZEmptyState(
        key: const Key('employee-orders-empty'),
        title: s['employeeOrdersEmptyTitle'],
        message: s['employeeOrdersEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    final list = ListView.separated(
      shrinkWrap: widget.embedded,
      physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.symmetric(vertical: ZSpace.md, horizontal: widget.embedded ? 0 : ZSpace.md),
      itemCount: shown.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
      itemBuilder: (_, i) => EmployeeOrderCard(
        key: Key('employee-order-${shown[i].id}'),
        order: shown[i],
        onTap: () => _open(shown[i]),
      ),
    );
    return widget.embedded ? list : RefreshIndicator(onRefresh: _load, child: list);
  }

  String _tabLabel(Strings s, _OrdersTab tab) => switch (tab) {
    _OrdersTab.all => s['orderTabAll'],
    _OrdersTab.active => s['orderTabActive'],
    _OrdersTab.completed => s['orderTabCompleted'],
    _OrdersTab.cancelled => s['orderTabCancelled'],
  };
}
