import "../access/partner_access.dart";
import "finance.dart";
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import '../shell/company_profile.dart';
import 'overview_sections.dart';
import 'schedule_screen.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';
import 'decline_screen.dart';
import 'order_filters.dart';
import 'order_navigation.dart';
import 'payment_widgets.dart' show payMethodLabel;
import 'payments_screen.dart';
import 'queue_sections.dart';
import 'v31_domain_switch.dart';
import 'v31_work_theme.dart';
import '../payments/orders_payments.dart';
import '../payments/payment_models.dart';
import 'today_screen.dart';
import '../realtime/live_reload.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;

/// Business home (V3.1 «Сегодня · входящие», BZ-V3-020): the request to decide first, the counters from the real
/// lists and settlement ledger, what else needs attention, today's orders and the remaining actions.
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
    this.openCalendar,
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

  /// The schedule tab; null hides its button on the «all done» state.
  final VoidCallback? openCalendar;

  /// Names the city under the header; null hides it (widget-test hosts).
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
  PaymentsPage? claims,
});

class _OverviewScreenState extends State<OverviewScreen> with WidgetsBindingObserver, LiveReload<OverviewScreen> {
  Future<_Overview>? _snapshot;
  String? _snapshotLang;
  Timer? _autoTimer;

  /// When the shown snapshot was read, and whether the connection was lost since.
  DateTime? _readAt;
  bool _offline = false;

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
    } catch (e) {
      // keep what is on screen, and say when it was read if the connection is gone
      if (mounted && revision == _revision && _readAt != null && isOfflineError(e)) setState(() => _offline = true);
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
    final payments = paymentsOf(widget.api);
    final claimsFuture = payments == null || !PartnerAccessScope.of(context).canHandlePayments
        ? Future<PaymentsPage?>.value(null)
        : _best(() => payments.payments(status: 'processing', limit: 1));
    final (orders, services, team) = await (
      widget.api.list(),
      widget.services.list(),
      widget.api.specialists(),
    ).wait;
    _readAt = CityTime.now();
    _offline = false;
    return (
      orders: orders,
      services: services,
      team: team,
      finance: await financeFuture,
      company: await companyFuture,
      unread: await unreadFuture ?? 0,
      claims: await claimsFuture,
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
    await openBusinessOrder(context, api: widget.api, order: order);
    if (mounted) await _refresh();
  }

  bool _busy = false;

  /// Says why a decision was refused, then shows the server state.
  Future<void> _decide(Order order, OrderAction action, {String? reason, String? comment}) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await widget.api.act(order.id, action, declineReason: reason, declineComment: comment);
      ZHaptics.success();
    } catch (e) {
      final key = e is! OrdersApiException ? 'actionFailed' : e.slotConflict ? 'slotConflict' : e.invalidState || e.notFound ? 'actionStale' : 'actionFailed';
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s[key])));
    }
    if (!mounted) return;
    await _refresh();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _decline(Order order) async {
    final choice = await showDeclineScreen(context, order);
    if (choice != null && mounted) await _decide(order, OrderAction.decline, reason: choice.reason, comment: choice.comment);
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

  /// One reported payment opens its order; several open the payments list.
  Future<void> _openClaims(PaymentsPage claims) async {
    final payments = paymentsOf(widget.api)!;
    final first = claims.items.firstOrNull;
    final api = widget.api;
    if (claims.total == 1 && first != null) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PaymentOrderScreen(api: payments, orderId: first.payment.orderId, orderNumber: first.payment.orderNumber ?? '', serviceTitle: first.serviceTitle),
      ));
    } else if (api is HttpOrdersApi) {
      await openCompanyPayments(context, api);
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentsScreen(api: payments)));
    }
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _scaffold));

  Widget _scaffold(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: FutureBuilder<_Overview>(
        future: _loadFor(s.lang),
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting && data == null) {
            return const SafeArea(bottom: false, child: BizLoading());
          }
          if (snapshot.hasError || data == null) return _failure(s, snapshot.error);
          return _content(context, s, data);
        },
      ),
    );
  }

  /// A first load that failed: the header stays, so notifications remain reachable.
  Widget _failure(Strings s, Object? error) {
    // The joint wait wraps the first failure; the orders call is the one that says there is no company.
    final cause = error is ParallelWaitError ? (error.errors as (AsyncError?, AsyncError?, AsyncError?)).$1?.error : error;
    final Widget state;
    if (cause is OrdersApiException && cause.notPartner) {
      state = BizEmptyState(key: const Key('not-linked'), title: s['notLinkedTitle'], message: s['notLinkedBody'], actionLabel: s['refresh'], onAction: _refresh);
    } else if (error != null && isOfflineError(error)) {
      state = BizOfflineState(key: const Key('overview-offline'), title: s['offlineTitle'], message: s['offlineStateBody'], retryLabel: s['retry'], onRetry: _refresh);
    } else {
      state = BizErrorState(title: s['overviewFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _refresh);
    }
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(top: ZSpace.sm),
        children: [
          _inset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HomeHeader(subtitle: MaterialLocalizations.of(context).formatMediumDate(CityTime.now()), unread: false, onNotifications: widget.openNotifications),
            const V31DomainSwitch(padding: EdgeInsets.only(top: ZSpace.sm)),
          ])),
          state,
        ],
      ),
    );
  }

  Widget _content(BuildContext context, Strings s, _Overview data) {
    final now = CityTime.now();
    final byTime = [...data.orders]..sort((a, b) => a.slot.compareTo(b.slot));
    // The request whose decision window closes first comes first.
    final pending = byTime.where((o) => o.canDecide).toList()
      ..sort((a, b) => (a.decisionDeadline ?? a.slot).compareTo(b.decisionDeadline ?? b.slot));
    final unassigned = byTime.where((o) => o.status == OrderStatus.confirmed && o.specialistId == null).toList();
    final inWork = byTime.where((o) => matchesOrderFilter(o, OrderFilter.inWork)).length;
    final today = byTime
        .where((o) => DateUtils.isSameDay(o.slot, now) && !o.canDecide && (o.isOpen || o.status == OrderStatus.completed))
        .toList();
    final upcoming = byTime.where((o) => o.isOpen && !o.canDecide && !unassigned.contains(o) && !today.contains(o) && o.slot.isAfter(now)).take(3).toList();
    final city = data.company?.city;
    final date = MaterialLocalizations.of(context).formatMediumDate(now);
    final access = PartnerAccessScope.of(context);
    final claims = data.claims;
    final urgent = pending.firstOrNull;
    // Frame 180: nothing waits for a decision or a master and no order is ahead.
    final allDone = pending.isEmpty && unassigned.isEmpty && (claims?.total ?? 0) == 0 && today.isEmpty && upcoming.isEmpty;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: ZSpace.sm, bottom: ZSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _inset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HomeHeader(subtitle: [date, ?city].join(' · '), unread: data.unread > 0, onNotifications: widget.openNotifications),
              const V31DomainSwitch(padding: EdgeInsets.only(top: ZSpace.sm)),
              const SizedBox(height: ZSpace.sm),
              if (_offline && _readAt != null) ...[BizStaleBanner(_readAt!), const SizedBox(height: ZSpace.sm)],
              if (urgent != null) ...[
                UrgentRequestCard(
                  key: Key('overview-order-${urgent.id}'),
                  order: urgent,
                  when: formatDayTime(s, urgent.slot),
                  busy: _busy,
                  onOpen: () => _openOrder(urgent),
                  onAccept: access.canDecideOrders ? () => _decide(urgent, OrderAction.confirm) : null,
                  onDecline: access.canDecideOrders ? () => _decline(urgent) : null,
                ),
                const SizedBox(height: ZSpace.sm),
              ],
              HomeStats(
                onDetails: _openToday,
                stats: [
                  HomeStat('${pending.length}', s['v2NewSub'], warn: pending.isNotEmpty, valueKey: const Key('kpi-new')),
                  HomeStat('${unassigned.length}', s['queueNoMaster'], warn: unassigned.isNotEmpty, valueKey: const Key('kpi-no-master')),
                  HomeStat('$inWork', s['orderTabInWork'], valueKey: const Key('kpi-in-work')),
                  HomeStat(data.finance == null ? '—' : formatPrice(data.finance!.todayRevenueTenge), s['v2Revenue'], valueKey: const Key('kpi-revenue')),
                ],
              ),
              for (final order in pending.skip(1).take(3))
                HomeAttentionRow(
                  key: Key('overview-order-${order.id}'),
                  title: s['v31OneMore'],
                  subtitle: '${order.serviceTitle} · ${formatDayTime(s, order.slot)}',
                  deadline: order.decisionDeadline,
                  semanticsLabel: order.orderNumber.isEmpty ? null : order.orderNumber,
                  onTap: () => _openOrder(order),
                ),
              for (final order in unassigned.take(3))
                HomeAttentionRow(
                  key: Key('overview-order-${order.id}'),
                  title: s['v31NeedsMaster'],
                  subtitle: '${order.serviceTitle} · ${formatDayTime(s, order.slot)}',
                  semanticsLabel: order.orderNumber.isEmpty ? null : order.orderNumber,
                  onTap: () => _openOrder(order),
                ),
              if (claims != null && claims.total > 0)
                HomeAttentionRow(
                  key: const Key('overview-payment-claim'),
                  title: claims.total == 1 ? s['v31PaymentCheck'] : '${s['v31PaymentCheck']} (${claims.total})',
                  subtitle: claims.items.isEmpty ? '' : '${payMethodLabel(s, claims.items.first.payment.method)} · ${formatPrice(claims.items.first.payment.amountTenge)}',
                  onTap: () => _openClaims(claims),
                ),
              if (allDone)
                BizEmptyState(
                  key: const Key('overview-all-done'),
                  title: s['allDoneTitle'],
                  message: s['allDoneBody'],
                  actionLabel: s['openSchedule'],
                  onAction: widget.openCalendar,
                )
              else if (pending.isEmpty && unassigned.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: ZSpace.sm),
                  child: Text(s['noNewRequests'], key: const Key('overview-no-attention'), style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
                ),
              HomeSection(s['v31TodayOrders'], action: s['v31Schedule'], actionKey: const Key('qa-schedule'), onAction: _openSchedule),
              if (today.isEmpty)
                Text(s['v2NoOrdersDay'], key: const Key('overview-no-today'), style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
            ])),
            for (final order in today)
              KeyedSubtree(key: Key('overview-order-${order.id}'), child: QueueRow(order: order, today: true, onTap: () => _openOrder(order))),
            if (upcoming.isNotEmpty) _inset(HomeSection(s['v2Upcoming'])),
            for (final order in upcoming)
              KeyedSubtree(key: Key('overview-order-${order.id}'), child: QueueRow(order: order, today: false, onTap: () => _openOrder(order))),
            _inset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HomeSection(s['v2Quick']),
              ZV31ListGroup(children: [
                for (final (key, title, action) in [
                  ('qa-add-service', s['qaAddService'], widget.openServices),
                  ('qa-team', s['qaTeam'], widget.openTeam),
                  ('qa-today', s['qaAnalytics'], _openToday),
                  if (widget.api is HttpOrdersApi && access.canHandlePayments)
                    ('qa-payments', s['payHubTitle'], () => openCompanyPayments(context, widget.api as HttpOrdersApi)),
                ])
                  ZV31ListRow(key: Key(key), title: title, onTap: action),
              ]),
            ])),
          ]),
        ),
      ),
    );
  }

  Widget _inset(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child);
}
