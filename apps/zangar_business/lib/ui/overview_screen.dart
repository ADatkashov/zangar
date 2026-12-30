import "../access/partner_access.dart";
import "finance.dart";
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import '../shell/company_profile.dart';
import 'overview_sections.dart';
import 'schedule_screen.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';
import 'order_screen.dart';
import 'order_tile.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';
import 'today_screen.dart';
import '../realtime/live_reload.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;

/// Business home (Design V2 «Сегодня»): header with the domain control, business hero, today's
/// numbers from the real lists and settlement ledger, orders that need attention and quick actions.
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

class _OverviewScreenState extends State<OverviewScreen> with WidgetsBindingObserver, LiveReload<OverviewScreen> {
  Future<_Overview>? _snapshot;
  String? _snapshotLang;
  Timer? _autoTimer;

  @override
  get liveTopics => overviewTopics;

  @override
  Future<void> liveReload() => _silentRefresh();

  /// The newest reload wins; an older answer is dropped.
  int _revision = 0;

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

  /// Timer, resume and live reload: the shown data stays until the new one has arrived, also when it fails.
  Future<void> _silentRefresh() async {
    if (!mounted) return;
    final revision = ++_revision;
    try {
      final data = await _fetch(Strings.of(context).lang);
      if (mounted && revision == _revision) setState(() { _snapshot = SynchronousFuture(data); });
    } catch (_) {
      // keep what is on screen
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
    _revision++;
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
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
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
    final now = CityTime.now();
    final byTime = [...data.orders]..sort((a, b) => a.slot.compareTo(b.slot));
    final pending = byTime.where((o) => o.canDecide).toList();
    final unassigned = byTime.where((o) => o.status == OrderStatus.confirmed && o.specialistId == null).toList();
    final attention = [...pending, ...unassigned];
    final active = byTime.where((o) => o.isOpen && !o.canDecide).length;
    final upcoming = byTime.where((o) => o.isOpen && !o.canDecide && !unassigned.contains(o) && !o.slot.isBefore(now)).take(3).toList();
    final doneToday = byTime.where((o) => o.status == OrderStatus.completed && DateUtils.isSameDay(o.slot, now)).length;
    final company = data.company;
    final city = company?.city;
    final date = MaterialLocalizations.of(context).formatMediumDate(now);
    final payments = widget.api is HttpOrdersApi && PartnerAccessScope.of(context).canHandlePayments;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DashboardHeader(
              subtitle: [date, ?city].join(' · '),
              unread: data.unread > 0,
              onNotifications: widget.openNotifications,
              onProfile: widget.openProfile,
            ),
            const WorkspaceSegments(padding: EdgeInsets.only(top: ZSpace.sm)),
            const SizedBox(height: ZSpace.md),
            DashboardHero(
              company: company?.tradeName ?? company?.legalName ?? s['appName'],
              status: company?.status.toUpperCase() == 'ACTIVE' ? s['companyActive'] : null,
              active: active,
              onCompany: widget.openProfile,
              onOrders: widget.openQueue,
            ),
            DashboardSection(s['v2Today'], action: s['detailsMore'], onAction: _openToday),
            _pair(
              DashboardMetric(
                key: const Key('kpi-revenue'),
                label: s['v2Revenue'],
                value: data.finance == null ? '—' : formatPrice(data.finance!.todayRevenueTenge),
                hint: s['v2RevenueSub'],
                icon: Icons.receipt_long_outlined,
              ),
              DashboardMetric(label: s['v2ActiveTitle'], value: '$active', hint: s['v2ActiveSub'], icon: Icons.assignment_outlined),
            ),
            const SizedBox(height: ZSpace.sm),
            _pair(
              DashboardMetric(key: const Key('kpi-new'), label: s['v2NewTitle'], value: '${pending.length}', hint: s['v2NewSub'], icon: Icons.schedule),
              DashboardMetric(label: s['v2DoneTitle'], value: '$doneToday', hint: s['v2DoneSub'], icon: Icons.check),
            ),
            if (payments) FinanceLink(api: widget.api as HttpOrdersApi),
            DashboardSection(s['v2Attention'], action: s['allOrders'], onAction: widget.openQueue),
            if (attention.isEmpty) Text(s['noNewRequests'], key: const Key('overview-no-attention')),
            for (final order in attention.take(3))
              OrderTile(key: Key('overview-order-${order.id}'), order: order, onTap: () => _openOrder(order)),
            if (upcoming.isNotEmpty) DashboardSection(s['v2Upcoming']),
            for (final order in upcoming)
              OrderTile(key: Key('overview-order-${order.id}'), order: order, onTap: () => _openOrder(order)),
            DashboardSection(s['v2Quick']),
            for (final (key, icon, label, action) in [
              ('qa-add-service', Icons.add, s['qaAddService'], widget.openServices),
              ('qa-schedule', Icons.calendar_month_outlined, s['qaSchedule'], _openSchedule),
              ('qa-team', Icons.groups_outlined, s['qaTeam'], widget.openTeam),
              ('qa-today', Icons.bar_chart, s['qaAnalytics'], _openToday),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: FilledButton.tonalIcon(key: Key(key), onPressed: action, icon: Icon(icon), label: Text(label)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: a),
      const SizedBox(width: ZSpace.sm),
      Expanded(child: b),
    ]),
  );
}
