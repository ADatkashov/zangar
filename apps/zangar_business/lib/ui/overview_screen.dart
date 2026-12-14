import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import '../shell/company_profile.dart';
import 'order_screen.dart';
import 'queue_screen.dart' show kindOf, statusLabel;
import 'schedule_screen.dart';
import 'services_screen.dart' show formatPrice;
import 'strings.dart';
import 'today_screen.dart';

/// Business home (reference 11): violet hero with the company identity and quick actions,
/// today's KPI tiles from the real lists plus the settlement-ledger revenue, and the latest
/// orders. Every value comes from the partner API; a missing older-server endpoint renders
/// its tile as unavailable instead of inventing a number.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.api,
    required this.services,
    required this.openQueue,
    required this.openServices,
    required this.openTeam,
    required this.openProfile,
    required this.openNotifications,
    this.companyLoader,
    this.autoRefreshInterval,
  });

  final OrdersApi api;
  final ServicesApi services;
  final VoidCallback openQueue;
  final VoidCallback openServices;
  final VoidCallback openTeam;
  final VoidCallback openProfile;
  final VoidCallback openNotifications;

  /// Company identity for the hero (trade name + status); null hides it (widget-test hosts).
  final Future<CompanyProfile> Function(String lang)? companyLoader;

  /// Interim instead of push: when set by the app entrypoint, the snapshot silently reloads
  /// on this interval and on app resume (data stays visible, no skeleton). Null = manual only.
  final Duration? autoRefreshInterval;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

typedef _Overview = ({
  List<Order> orders,
  List<OfferService> services,
  List<Specialist> team,
  PartnerFinance? finance,
  CompanyProfile? company,
  int unread,
});

/// Business violet (the app-local accent, see app.dart) and the reference 11 pastel tiles.
const _violet = Color(0xFF7025EF);
const _violetDeep = Color(0xFF5B21B6);
const _violetSoft = Color(0xFF8B5CF6);

class _OverviewScreenState extends State<OverviewScreen> with WidgetsBindingObserver {
  Future<_Overview>? _snapshot;
  String? _snapshotLang;
  bool _promoDismissed = false;
  Timer? _autoTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoTimer = Timer.periodic(interval, (_) => _silentRefresh());
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoRefreshInterval != null) _silentRefresh();
  }

  /// Timer/resume reload: replaces the snapshot future; FutureBuilder keeps the previous
  /// data visible while waiting (no skeleton flash, stale data only on failure).
  Future<void> _silentRefresh() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      await _refresh();
    } finally {
      _refreshing = false;
    }
  }

  Future<T?> _best<T>(Future<T> Function() load) async {
    try {
      return await load();
    } catch (_) {
      return null; // older server / optional seam: the tile degrades, the screen never does
    }
  }

  // The language is read in build (Localizations lookup is illegal in initState); the
  // snapshot is cached per language, mirroring ProfileScreen's company loader.
  Future<_Overview> _loadFor(String lang) {
    if (_snapshot == null || _snapshotLang != lang) {
      _snapshotLang = lang;
      _snapshot = _fetch(lang);
    }
    return _snapshot!;
  }

  Future<_Overview> _fetch(String lang) async {
    final financeFuture = _best(widget.api.financeSummary);
    final companyFuture = widget.companyLoader == null ? Future<CompanyProfile?>.value(null) : _best(() => widget.companyLoader!(lang));
    final unreadFuture = _best(() async => (await widget.api.notifications()).unread);
    final (orders, services, team) = await (
      widget.api.list(),
      widget.services.list(),
      widget.api.specialists(),
    ).wait;
    return (
      orders: orders,
      services: services,
      team: team,
      finance: await financeFuture,
      company: await companyFuture,
      unread: await unreadFuture ?? 0,
    );
  }

  Future<void> _refresh() async {
    final lang = Strings.of(context).lang;
    final request = _fetch(lang);
    setState(() {
      _snapshotLang = lang;
      _snapshot = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder renders the failure and provides a retry.
    }
  }

  Future<void> _openOrder(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(order: order, api: widget.api),
      ),
    );
    if (mounted) await _refresh();
  }

  void _openToday() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TodayScreen(api: widget.api)),
    );
  }

  void _openSchedule() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ScheduleScreen(api: widget.api)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: FutureBuilder<_Overview>(
        future: _loadFor(s.lang),
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting && data == null) {
            return ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                for (var i = 0; i < 3; i++)
                  const Padding(
                    padding: EdgeInsets.only(bottom: ZSpace.md),
                    child: ZSkeleton(height: 120),
                  ),
              ],
            );
          }
          if (snapshot.hasError || data == null) {
            if (snapshot.error != null && isOfflineError(snapshot.error!)) {
              return ZOfflineState(
                key: const Key('overview-offline'),
                title: s['offlineTitle'],
                message: s['offlineBody'],
                retryLabel: s['retry'],
                onRetry: _refresh,
              );
            }
            return ZErrorState(
              title: s['overviewFailed'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _refresh,
            );
          }
          return _content(context, s, data);
        },
      ),
    );
  }

  Widget _content(BuildContext context, Strings s, _Overview data) {
    final pending = data.orders.where((order) => order.canDecide).toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
    final active = data.orders.where((order) => order.isOpen && !order.canDecide).length;
    final needAssignment = data.orders
        .where((order) => order.status == OrderStatus.confirmed && order.specialistId == null)
        .length;
    final latest = [...data.orders]..sort((a, b) => b.slot.compareTo(a.slot));

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _hero(context, s, data),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _todayCard(context, s, pendingCount: pending.length, inWork: active, waiting: needAssignment, finance: data.finance),
                if (!_promoDismissed) ...[
                  const SizedBox(height: ZSpace.md),
                  _promo(context, s),
                ],
                const SizedBox(height: ZSpace.lg),
                _sectionHeader(context, s['homeLatestOrders'], Theme.of(context).textTheme.titleLarge, s['allOrders'], widget.openQueue),
                const SizedBox(height: ZSpace.sm),
                _latestCard(context, s, latest.take(3).toList()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- violet hero (reference 11 header block) -------------------------------------------------------------

  Widget _hero(BuildContext context, Strings s, _Overview data) {
    final t = Theme.of(context).textTheme;
    final company = data.company;
    final companyName = company?.tradeName ?? company?.legalName ?? s['appName'];
    final isActive = company?.status.toUpperCase() == 'ACTIVE';
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_violetDeep, _violet, _violetSoft],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(14),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.sm, ZSpace.lg, ZSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const ZangarSparkleMark(size: 34, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ZANGAR',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5),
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
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        key: const Key('tab-notifications'),
                        tooltip: s['notificationsTitle'],
                        onPressed: widget.openNotifications,
                        icon: const Icon(Icons.notifications_none_outlined, color: Colors.white),
                      ),
                      if (data.unread > 0)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(color: Color(0xFFFF4D4F), shape: BoxShape.circle),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: ZSpace.xs),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: IconButton(
                      key: const Key('open-profile'),
                      tooltip: s['account'],
                      onPressed: widget.openProfile,
                      icon: const Icon(Icons.person_outline, color: _violet),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['homeWelcome'],
                style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.sm),
              InkWell(
                key: const Key('hero-company'),
                onTap: widget.openProfile,
                borderRadius: BorderRadius.circular(ZSpace.radius),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                      child: const Icon(Icons.storefront_outlined, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Text(
                        companyName,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (isActive) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFD9FBE7), borderRadius: BorderRadius.circular(999)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle, size: 13, color: Color(0xFF067647)),
                            const SizedBox(width: 4),
                            Text(
                              s['companyActive'],
                              style: const TextStyle(color: Color(0xFF067647), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.xs),
                    ],
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _quickAction(context, s, Icons.add_circle, s['qaAddService'], const Key('qa-add-service'), widget.openServices)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: _quickAction(context, s, Icons.calendar_month_outlined, s['qaSchedule'], const Key('qa-schedule'), _openSchedule)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: _quickAction(context, s, Icons.groups_outlined, s['qaTeam'], const Key('qa-team'), widget.openTeam)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: _quickAction(context, s, Icons.bar_chart, s['qaAnalytics'], const Key('qa-today'), _openToday)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Section title + trailing link. Below 300dp of content width the link drops under the
  /// title: at 320dp screens with 200% text the row would squeeze the title narrower than
  /// its first word (RenderFlex overflow). 300 (not 360) keeps the reference row layout on
  /// regular phones, whose card content is ~347dp at 411dp wide.
  Widget _sectionHeader(BuildContext context, String title, TextStyle? style, String actionLabel, VoidCallback onPressed) {
    final button = TextButton(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(actionLabel, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: ZSpace.xs),
          const Icon(Icons.arrow_forward, size: 16),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 300) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: style), button],
          );
        }
        return Row(children: [Expanded(child: Text(title, style: style)), button]);
      },
    );
  }

  Widget _quickAction(BuildContext context, Strings s, IconData icon, String label, Key key, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.xs, vertical: ZSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: _violet, size: 30),
              const SizedBox(height: ZSpace.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF1D1B2E), fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- today overview + KPI tiles ---------------------------------------------------------------------------

  Widget _todayCard(BuildContext context, Strings s, {required int pendingCount, required int inWork, required int waiting, required PartnerFinance? finance}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;
    return _RefCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(context, s['homeTodayOverview'], t.titleMedium?.copyWith(fontWeight: FontWeight.w700), s['detailsMore'], _openToday),
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _kpiTile(
                  context,
                  icon: Icons.shopping_bag_outlined,
                  iconColor: _violet,
                  bg: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                  value: '$pendingCount',
                  label: s['kpiNewOrders'],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: _kpiTile(
                  context,
                  icon: Icons.check_circle_outline,
                  iconColor: const Color(0xFF079455),
                  bg: dark ? const Color(0xFF173325) : const Color(0xFFE8F8EE),
                  value: '$inWork',
                  label: s['kpiInWork'],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: _kpiTile(
                  context,
                  icon: Icons.schedule_outlined,
                  iconColor: const Color(0xFFDC6803),
                  bg: dark ? const Color(0xFF3A2A14) : const Color(0xFFFFF1E6),
                  value: '$waiting',
                  label: s['kpiWaiting'],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: _kpiTile(
                  context,
                  icon: Icons.paid_outlined,
                  iconColor: const Color(0xFF079455),
                  bg: dark ? const Color(0xFF173325) : const Color(0xFFE6F7F1),
                  value: finance == null ? '—' : formatPrice(finance.todayRevenueTenge),
                  label: s['kpiRevenue'],
                  key: const Key('kpi-revenue'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiTile(BuildContext context, {required IconData icon, required Color iconColor, required Color bg, required String value, required String label, Key? key}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Container(
      key: key,
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: ZSpace.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, softWrap: false, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: value.length > 7 ? 14 : null)),
          ),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }

  // ---- promo banner + latest orders -------------------------------------------------------------------------

  Widget _promo(BuildContext context, Strings s) {
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('promo-banner'),
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? const [Color(0xFF2E2350), Color(0xFF3B2A72)] : const [Color(0xFFEFEBFF), Color(0xFFF7F3FF)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: _violet, shape: BoxShape.circle),
            child: const Icon(Icons.emoji_events_outlined, color: Color(0xFFFFC24B), size: 24),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['promoTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: _violet)),
                const SizedBox(height: 2),
                Text(s['promoBody'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
              ],
            ),
          ),
          Icon(Icons.trending_up, color: _violet.withValues(alpha: 0.5), size: 30),
          IconButton(
            key: const Key('promo-close'),
            tooltip: s['close'],
            onPressed: () => setState(() => _promoDismissed = true),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _latestCard(BuildContext context, Strings s, List<Order> latest) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return _RefCard(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: latest.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Center(child: Text(s['noNewRequests'], style: t.bodyMedium?.copyWith(color: z.muted))),
            )
          : Column(
              children: [
                for (var i = 0; i < latest.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 68, color: z.outline.withValues(alpha: 0.6)),
                  InkWell(
                    onTap: () => _openOrder(latest[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: _violet.withValues(alpha: 0.1), shape: BoxShape.circle),
                            child: const Icon(Icons.home_work_outlined, color: _violet, size: 22),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  latest[i].orderNumber.isEmpty ? latest[i].serviceTitle : '№${latest[i].orderNumber}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  latest[i].orderNumber.isEmpty ? formatWhen(s.lang, latest[i].slot) : '${latest[i].serviceTitle} · ${formatWhen(s.lang, latest[i].slot)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodySmall?.copyWith(color: z.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: ZStatusBadge(kind: kindOf(latest[i].status), label: statusLabel(s, latest[i].status)),
                            ),
                          ),
                          const SizedBox(width: ZSpace.xs),
                          Icon(Icons.chevron_right, color: z.muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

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
