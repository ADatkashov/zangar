import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'order_presentation.dart' show kindOf, statusLabel;
import 'price_format.dart' show formatPrice;
import 'strings.dart';
import 'specialist_presentation.dart';
import 'employee_card.dart';

enum _OrdersTab { all, active, completed, cancelled }

/// The orders of one specialist (ref 54): violet header, identity card with the real
/// order count and published rating, tab chips with counts, and order cards carrying the
/// partner-contract price when present. Orders are read from the partner list and
/// filtered by `specialistId`; the rating comes from the same stats endpoint as the profile.
class EmployeeOrdersScreen extends StatefulWidget {
  const EmployeeOrdersScreen({super.key, required this.api, required this.specialist});

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeOrdersScreen> createState() => _EmployeeOrdersScreenState();
}

class _EmployeeOrdersScreenState extends State<EmployeeOrdersScreen> {
  List<Order>? _orders;
  SpecialistStats? _stats;
  Object? _error;
  bool _loading = true;
  _OrdersTab _tab = _OrdersTab.all;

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
    return Scaffold(
      body: Column(
        children: [
          _header(s),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  /// Violet reference header (ref 54): wordmark row with back/refresh, centered title.
  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B21B6), Color(0xFF7025EF), Color(0xFF8B5CF6)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
                  const ZangarSparkleMark(size: 26, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ZANGAR',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'BUSINESS',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('employee-orders-refresh'),
                    tooltip: s['refresh'],
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['employeeOrders'],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Identity card (ref 54): initials avatar (no photo API), name, specialty, activity
  /// pill, then the real total order count and published rating from the server stats.
  Widget _identityCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final rating = _stats?.ratingAvg == null
        ? '—'
        : _stats!.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');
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
                  ? const Color(0xFF2E2350)
                  : const Color(0xFFF1EBFF),
              child: Text(
                specialistInitials(widget.specialist.name),
                style: theme.textTheme.titleLarge?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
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
                  if (widget.specialist.active)
                    ZStatusBadge(kind: ZStatusKind.confirmed, label: s['employeeActive'])
                  else
                    ZStatusBadge(kind: ZStatusKind.declined, label: s['inactive']),
                ],
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            statColumn(
              Icons.calendar_month_outlined,
              const Color(0xFF7025EF),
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
      children: [
        _identityCard(s),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
            children: [
              for (final tab in _OrdersTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.sm),
                  child: ChoiceChip(
                    key: Key('employee-orders-tab-${tab.name}'),
                    label: Text('${_tabLabel(s, tab)} (${all.where((order) => _in(tab, order)).length})', style: _tab == tab ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w700) : null),
                    selectedColor: ZangarColors.of(context).primary,
                    showCheckmark: false,
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
                ),
            ],
          )),
        ),
        Expanded(child: _listBody(s, shown)),
      ],
    );
  }

  Widget _listBody(Strings s, List<Order> shown) {
    if (_loading && _orders == null) {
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
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: shown.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
        itemBuilder: (_, i) => _card(s, shown[i]),
      ),
    );
  }

  String _tabLabel(Strings s, _OrdersTab tab) => switch (tab) {
    _OrdersTab.all => s['orderTabAll'],
    _OrdersTab.active => s['orderTabActive'],
    _OrdersTab.completed => s['orderTabCompleted'],
    _OrdersTab.cancelled => s['orderTabCancelled'],
  };

  String? _priceLabel(Strings s, Order order) {
    final amount = order.priceFrom;
    if (amount == null) return null;
    return switch (order.priceType) {
      'fixed' => formatPrice(amount),
      'from' => '${s['priceFromPrefix']} ${formatPrice(amount)}',
      _ => null,
    };
  }

  Widget _factRow(IconData icon, String value, Color iconColor, Color textColor) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: iconColor),
      const SizedBox(width: ZSpace.xs),
      Expanded(
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: textColor),
        ),
      ),
    ],
  );

  Widget _card(Strings s, Order order) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final price = _priceLabel(s, order);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ZCard(
      key: Key('employee-order-${order.id}'),
      onTap: () => _open(order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
              const SizedBox(width: ZSpace.sm),
              if (order.orderNumber.isNotEmpty)
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(
                    '#${order.orderNumber}',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                  ),
                ),
              const Spacer(),
              if (price != null)
                Flexible(
                  flex: 3,
                  child: Text(
                    price,
                    key: Key('employee-order-price-${order.id}'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF), size: 26),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.serviceTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: ZSpace.xs),
                    _factRow(Icons.location_on_outlined, order.address, const Color(0xFF7025EF), colors.muted),
                    const SizedBox(height: ZSpace.xs),
                    _factRow(
                      Icons.calendar_today_outlined,
                      formatWhen(s.lang, order.slot),
                      const Color(0xFF7025EF),
                      colors.muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.xs),
              Icon(Icons.chevron_right, color: colors.muted),
            ],
          ),
          if (order.urgent) ...[
            const SizedBox(height: ZSpace.xs),
            Text(
              s['urgentOrder'],
              style: theme.textTheme.bodySmall?.copyWith(color: colors.danger, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
