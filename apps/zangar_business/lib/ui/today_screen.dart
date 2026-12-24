import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'overview_sections.dart' show serviceCategoryTitles;
import 'order_screen.dart';
import 'schedule_screen.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';

/// Today's real numbers (reference 14): violet header, the day's order count with its delta
/// to yesterday, four pastel state tiles, key metrics (ledger revenue, average check,
/// completion rate) and the orders that need a decision. Every figure comes from the partner
/// lists / finance summary; unavailable finance renders as an em dash, never an invented sum.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.api, this.services, this.now});

  final OrdersApi api;

  /// Names the category of each attention row's service; rows show the service alone without it.
  final ServicesApi? services;

  /// Injected in tests; the app uses the device clock.
  final DateTime? now;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

const _violet = Color(0xFF7025EF);
const _violetDeep = Color(0xFF5B21B6);
const _violetSoft = Color(0xFF8B5CF6);

class _TodayScreenState extends State<TodayScreen> {
  List<Order>? _orders;
  PartnerFinance? _finance;
  bool _failed = false;
  bool _loading = false;
  Map<String, String> _categories = const {};

  Future<void> _loadCategories() async {
    final services = widget.services;
    if (services == null) return;
    final lang = Strings.of(context).lang;
    try {
      final list = await services.list();
      final titles = serviceCategoryTitles(list, await services.categories(), lang);
      if (mounted) setState(() => _categories = titles);
    } catch (_) {
      // Best effort: the category is a caption, never a reason to fail the summary.
    }
  }

  String _serviceLine(Order order) {
    final category = _categories[order.serviceId];
    return category == null ? order.serviceTitle : '$category · ${order.serviceTitle}';
  }

  DateTime get _today => widget.now ?? DateTime.now();

  bool _isDay(Order order, DateTime day) {
    final at = order.slot;
    return at.year == day.year && at.month == day.month && at.day == day.day;
  }

  bool _isToday(Order order) => _isDay(order, _today);

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCategories());
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final financeFuture = _financeBestEffort();
    try {
      final orders = await widget.api.list();
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    final finance = await financeFuture;
    if (mounted && finance != null) setState(() => _finance = finance);
  }

  Future<PartnerFinance?> _financeBestEffort() async {
    try {
      return await widget.api.financeSummary();
    } catch (_) {
      return null; // older server: the metrics render their em dash
    }
  }

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _load();
  }

  void _openSchedule() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ScheduleScreen(api: widget.api)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // The violet gradient continues behind the first card (reference 14): the title row stays fixed
    // while the cards scroll over the gradient.
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 150,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.55, 1],
                  colors: [Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0), Theme.of(context).scaffoldBackgroundColor],
                ),
              ),
              child: _gradient(),
            ),
          ),
          Column(
            children: [
              _header(s),
              Expanded(child: _body(s)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gradient() => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_violetDeep, _violet, _violetSoft],
      ),
    ),
  );

  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              tooltip: s['back'],
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    s['todayTitle'],
                    textAlign: TextAlign.center,
                    style: t.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDay(s.lang, _today),
                    style: t.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('today-schedule'),
              tooltip: s['scheduleTitle'],
              onPressed: _openSchedule,
              icon: const Icon(
                Icons.calendar_month_outlined,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _orders == null) {
      return ZErrorState(
        key: const Key('today-error'),
        title: s['todayFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _orders;
    if (all == null) return const Center(child: CircularProgressIndicator());
    final today = all.where(_isToday).toList();
    final yesterday = all
        .where((o) => _isDay(o, _today.subtract(const Duration(days: 1))))
        .length;
    final waiting = today
        .where((order) => order.status == OrderStatus.pending)
        .length;
    final inWork = today
        .where((order) => order.isOpen && order.status != OrderStatus.pending)
        .length;
    final completed = today
        .where((order) => order.status == OrderStatus.completed)
        .length;
    final cancelled = today
        .where(
          (order) =>
              order.status == OrderStatus.cancelled ||
              order.status == OrderStatus.declined,
        )
        .length;
    final completion = today.isEmpty
        ? 0
        : (completed * 100 / today.length).round();
    final attention = _attention(today);
    final revenue = _finance?.todayRevenueTenge;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.md,
          ZSpace.md,
          ZSpace.lg,
        ),
        children: [
          _summaryCard(s, today.length, yesterday),
          const SizedBox(height: ZSpace.md),
          _stateTiles(
            s,
            inWork: inWork,
            waiting: waiting,
            completed: completed,
            cancelled: cancelled,
          ),
          const SizedBox(height: ZSpace.md),
          _metricsCard(
            s,
            revenue: revenue,
            average: _finance?.todayAverageTenge,
            completion: completion,
          ),
          const SizedBox(height: ZSpace.lg),
          if (today.isEmpty)
            ZEmptyState(
              key: const Key('today-empty'),
              title: s['todayEmptyTitle'],
              message: s['todayEmptyBody'],
              actionLabel: s['refresh'],
              onAction: _load,
            )
          else if (attention.isEmpty)
            ZCard(
              key: const Key('today-all-good'),
              child: Row(
                children: [
                  const Icon(Icons.verified_outlined),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['todayAllGoodTitle'],
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          s['todayAllGoodBody'],
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            _attentionCard(s, attention),
        ],
      ),
    );
  }

  Widget _summaryCard(Strings s, int orders, int yesterday) {
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final delta = yesterday == 0
        ? null
        : ((orders - yesterday) * 100 / yesterday).round();
    return _RefCard(
      key: const Key('today-summary'),
      child: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF2E2350) : const Color(0xFFEBE3FD),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_available_outlined,
              color: _violet,
              size: 40,
            ),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['todayOrders'],
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: ZSpace.xs),
                Wrap(
                  spacing: ZSpace.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '$orders',
                      key: const Key('today-orders-count'),
                      style: text.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    if (delta != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F8EE),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (delta != 0)
                              Icon(delta > 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: const Color(0xFF067647)),
                            Flexible(
                              child: Text(
                                '${delta >= 0 ? '+' : ''}$delta% ${s['todayYesterday']}',
                                style: const TextStyle(
                                  color: Color(0xFF067647),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stateTiles(
    Strings s, {
    required int inWork,
    required int waiting,
    required int completed,
    required int cancelled,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _stateTile(
            s,
            Icons.play_circle_outline,
            const Color(0xFF079455),
            dark ? const Color(0xFF173325) : const Color(0xFFE8F8EE),
            inWork,
            s['todayInWork'],
            const Key('today-in-work'),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: _stateTile(
            s,
            Icons.schedule_outlined,
            const Color(0xFFDC6803),
            dark ? const Color(0xFF3A2A14) : const Color(0xFFFFF1E6),
            waiting,
            s['todayWaiting'],
            const Key('today-waiting'),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: _stateTile(
            s,
            Icons.check_circle_outline,
            const Color(0xFF2470E0),
            dark ? const Color(0xFF1B2A4A) : const Color(0xFFEAF2FE),
            completed,
            s['todayCompleted'],
            const Key('today-completed'),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: _stateTile(
            s,
            Icons.cancel_outlined,
            _violet,
            dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
            cancelled,
            s['todayCancelled'],
            const Key('today-cancelled'),
          ),
        ),
      ],
    );
  }

  Widget _stateTile(
    Strings s,
    IconData icon,
    Color iconColor,
    Color bg,
    int value,
    String label,
    Key key,
  ) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(
        ZSpace.sm,
        ZSpace.md,
        ZSpace.sm,
        ZSpace.md,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142A0C8C),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 32),
          const SizedBox(height: ZSpace.sm),
          Text(
            '$value',
            style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium?.copyWith(color: colors.ink),
          ),
        ],
      ),
    );
  }

  Widget _metricsCard(
    Strings s, {
    required int? revenue,
    required int? average,
    required int completion,
  }) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    Widget metric(IconData icon, String value, String label, {Key? valueKey}) =>
        Expanded(
          child: Column(
            children: [
              Icon(icon, color: _violet, size: 32),
              const SizedBox(height: ZSpace.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  key: valueKey,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(color: colors.muted),
              ),
            ],
          ),
        );
    Widget divider() => Container(
      width: 1,
      height: 52,
      color: colors.outline.withValues(alpha: 0.7),
    );
    return _RefCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s['todayKeyMetrics'],
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.sm),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.6)),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(
                Icons.paid_outlined,
                revenue == null ? '—' : formatPrice(revenue),
                s['kpiRevenue'],
              ),
              divider(),
              metric(
                Icons.bar_chart,
                average == null ? '—' : formatPrice(average),
                s['todayAvgCheck'],
              ),
              divider(),
              metric(
                Icons.check_circle_outline,
                '$completion%',
                s['todayCompletion'],
                valueKey: const Key('today-completion'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _attentionCard(
    Strings s,
    List<({Order order, String reason})> attention,
  ) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _RefCard(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.sm,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: Text(
              '${s['todayAttention']} (${attention.length})',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.6)),
          for (var i = 0; i < attention.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 68,
                color: colors.outline.withValues(alpha: 0.6),
              ),
            Builder(
              builder: (context) {
                final order = attention[i].order;
                final pending = order.status == OrderStatus.pending;
                final icon = order.urgent
                    ? Icons.warning_amber_outlined
                    : (pending
                          ? Icons.schedule_outlined
                          : Icons.event_available_outlined);
                final iconColor = order.urgent
                    ? const Color(0xFFD92D20)
                    : (pending ? const Color(0xFFDC6803) : _violet);
                final bg = order.urgent
                    ? (dark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC))
                    : (pending
                          ? (dark
                                ? const Color(0xFF3A2A14)
                                : const Color(0xFFFFF1E6))
                          : (dark
                                ? const Color(0xFF2E2350)
                                : const Color(0xFFF1EBFF)));
                return InkWell(
                  key: Key('today-attention-${order.id}'),
                  onTap: () => _open(order),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZSpace.md,
                      vertical: ZSpace.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: iconColor, size: 28),
                        ),
                        const SizedBox(width: ZSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.orderNumber.isEmpty
                                    ? order.serviceTitle
                                    : order.orderNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                order.orderNumber.isEmpty
                                    ? formatWhen(s.lang, order.slot)
                                    : _serviceLine(order),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium?.copyWith(
                                  color: colors.ink,
                                ),
                              ),
                              Text(
                                attention[i].reason,
                                style: text.bodyMedium?.copyWith(
                                  color: pending || order.urgent
                                      ? colors.danger
                                      : colors.muted,
                                  fontWeight: pending || order.urgent
                                      ? FontWeight.w600
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: ZSpace.xs),
                        Icon(Icons.chevron_right, color: colors.muted),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  /// One row per order that needs a decision, earliest booking first; an urgent flag is a second reason for an order
  /// that is already waiting or unassigned.
  List<({Order order, String reason})> _attention(List<Order> today) {
    final s = Strings.of(context);
    final rows = <({Order order, String reason})>[];
    String waited(Order o) {
      final deadline = o.decisionDeadline;
      if (deadline == null) return '';
      final minutes = _today
          .difference(deadline.subtract(const Duration(minutes: 30)))
          .inMinutes;
      return minutes < 1
          ? ''
          : ' · ${s['todayWaitedMinutes'].replaceAll('{n}', '$minutes')}';
    }

    for (final order in today) {
      if (order.status == OrderStatus.pending) {
        final base = '${s['attentionPending']}${waited(order)}';
        rows.add((
          order: order,
          reason: order.urgent ? '$base · ${s['urgentOrder']}' : base,
        ));
      } else if (order.status == OrderStatus.confirmed &&
          order.specialistId == null) {
        rows.add((
          order: order,
          reason: order.urgent
              ? '${s['attentionNoSpecialist']} · ${s['urgentOrder']}'
              : s['attentionNoSpecialist'],
        ));
      }
    }
    rows.sort((a, b) => a.order.slot.compareTo(b.order.slot));
    return rows;
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ZSpace.md),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: padding, child: child),
    );
  }
}
