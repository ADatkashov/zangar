import "../access/partner_access.dart";
import "finance.dart";
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import '../shell/company_profile.dart';
import 'order_screen.dart';
import 'overview_sections.dart';
import 'schedule_screen.dart';
import 'price_format.dart' show formatPrice;
import 'biz_chrome.dart';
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
  Map<String, String> categories,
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
    final categoriesFuture = _best(widget.services.categories);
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
      categories: serviceCategoryTitles(services, await categoriesFuture ?? const [], lang),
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
      MaterialPageRoute<void>(builder: (_) => TodayScreen(api: widget.api, services: widget.services)),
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
                if (widget.api is HttpOrdersApi && PartnerAccessScope.of(context).canHandlePayments) FinanceLink(api: widget.api as HttpOrdersApi),
                if (!_promoDismissed) ...[
                  const SizedBox(height: ZSpace.md),
                  OverviewPromo(onDismiss: () => setState(() => _promoDismissed = true)),
                ],
                const SizedBox(height: ZSpace.lg),
                OverviewLatestOrders(
                  orders: latest.take(3).toList(),
                  categories: data.categories,
                  header: _sectionHeader(context, s['homeLatestOrders'], Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), s['allOrders'], widget.openQueue),
                  onOpen: _openOrder,
                ),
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
    return ZIosStatusBarOnDark(child: Container(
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
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: MediaQuery.withNoTextScaling(child: const BizBrand(scale: 1.35))),
                    ),
                  ),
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
                style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 28),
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
                      child: Row(
                        children: [
                    Flexible(
                      child: Text(
                        companyName,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 17),
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: ZSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Container(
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
                        ),
                      ),
                    ],
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: OverviewQuickAction(key: const Key('qa-add-service'), icon: Icons.add_circle, label: s['qaAddService'], onTap: widget.openServices)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: OverviewQuickAction(key: const Key('qa-schedule'), icon: Icons.calendar_month_outlined, label: s['qaSchedule'], onTap: _openSchedule)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: OverviewQuickAction(key: const Key('qa-team'), icon: Icons.groups_outlined, label: s['qaTeam'], onTap: widget.openTeam)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: OverviewQuickAction(key: const Key('qa-today'), icon: Icons.bar_chart, label: s['qaAnalytics'], onTap: _openToday)),
                ],
              ),
            ],
          ),
        ),
      ),
    ));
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

  // ---- today overview + KPI tiles ---------------------------------------------------------------------------

  Widget _todayCard(BuildContext context, Strings s, {required int pendingCount, required int inWork, required int waiting, required PartnerFinance? finance}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;
    return OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(context, s['homeTodayOverview'], t.titleMedium?.copyWith(fontWeight: FontWeight.w700), s['detailsMore'], _openToday),
          const SizedBox(height: ZSpace.sm),
          IntrinsicHeight(child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
          )),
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
            child: Text(value, maxLines: 1, softWrap: false, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: value.length > 7 ? 16 : null)),
          ),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, softWrap: false, style: t.bodySmall?.copyWith(color: z.muted))),
        ],
      ),
    );
  }

}

