import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../finance/finance_api.dart';
import '../orders/master_location_api.dart';
import '../order_actions/order_actions_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../partners/partners_api.dart';
import '../specialists/specialist_profile_api.dart';
import '../realtime/live.dart';
import 'order_actions_bar.dart';
import 'order_communications_tab.dart';
import 'order_detail_tabs.dart';
import 'order_estimate_tab.dart';
import 'order_master_location.dart';
import 'order_overview_tab.dart';
import 'order_payment_tab.dart';
import 'order_presentation.dart';
import 'localization/wire_strings.dart';
import 'order_v31.dart';
import 'strings.dart';
import 'wired/derive.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.order,
    required this.api,
    this.extrasApi,
    this.finance,
    this.masterLocation,
    this.partners,
    this.initialTab = 'overview',
  });

  /// Tab id the card opens on.
  final String initialTab;

  /// Overrides the client derived from [api] (tests). Tells a direct payment from an online one.
  final FinanceApi? finance;

  /// Overrides the client derived from [api] (tests).
  final MasterLocationApi? masterLocation;

  /// Overrides the client derived from [api] (tests).
  final PartnersApi? partners;

  /// Customer note, client name and specialist rating; screens without it show an honest absence.
  final OrderExtrasApi? extrasApi;
  final ControlOrder order;
  final ControlOrdersApi api;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  static const _tabs = <(String, String)>[
    ('overview', 'odTabOverview'),
    ('estimate', 'odTabEstimate'),
    ('specialist', 'odTabSpecialist'),
    ('photos', 'odTabPhotos'),
    ('messages', 'odTabMessages'),
    ('statuses', 'odTabStatuses'),
    ('payment', 'odTabPayment'),
  ];

  /// The order as last read; a live signal reads it again.
  late ControlOrder _order = widget.order;
  late final MasterLocationApi? _master = widget.masterLocation ?? deriveMasterLocation(widget.api);
  late final SpecialistProfileApi? _profiles = deriveSpecialistProfile(widget.api);
  late final PartnersApi? _partners = widget.partners ?? derivePartnersOfOrders(widget.api);
  int _revision = 0;

  /// A refund whose answer never arrived is retried with the same key while the card is open.
  late final OrderActionsApi? _actions = orderActionsOf(widget.api);
  List<AuditEvent>? _events;
  List<ControlEstimate>? _estimates;
  bool _failed = false;
  bool _estimatesFailed = false;
  late int _tab = _tabs.indexWhere((t) => t.$1 == widget.initialTab).clamp(0, _tabs.length - 1);
  OrderExtras? _extras;
  Object? _extrasError;
  OrderSettlement? _settlement;
  late final FinanceApi? _finance = widget.finance ?? deriveFinance(widget.api);

  /// The payment of the order when it is direct; null for an online one or without finance access.
  Future<FinancePaymentDetail?>? _directLoad;
  FinancePaymentDetail? _direct;

  @override
  void initState() {
    super.initState();
    _load();
    _loadEstimates();
    _loadExtras();
    _loadSettlement();
    _loadDirect();
  }

  void _loadDirect() {
    final intent = _order.paymentIntentId;
    final api = _finance;
    if (intent == null || api == null) return;
    Future<FinancePaymentDetail?> fetch() async {
      try {
        final d = await api.payment(intent);
        return d.payment.mode == 'direct' ? d : null;
      } on Object {
        return null; // the settlement view reports its own failure
      }
    }

    final load = fetch();
    _directLoad = load;
    load.then((d) {
      if (mounted) setState(() => _direct = d);
    });
  }

  Future<void> _loadExtras() async {
    final api = widget.extrasApi;
    if (api == null) return;
    try {
      final e = await api.extras(widget.order.id);
      if (!mounted) return;
      setState(() {
        _extras = e;
        _extrasError = null;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _extrasError = e);
    }
  }

  Future<void> _loadSettlement() async {
    final intent = _order.paymentIntentId;
    if (intent == null) return;
    try {
      final st = await widget.api.settlement(intent);
      if (mounted) setState(() => _settlement = st);
    } on Object {
      // the overview then simply omits the payment status; the payment tab reports the failure itself
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final e = await widget.api.events(widget.order.id);
      if (mounted) setState(() => _events = e);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _loadEstimates() async {
    setState(() => _estimatesFailed = false);
    try {
      final e = await widget.api.estimates(widget.order.id);
      if (mounted) setState(() => _estimates = e);
    } catch (_) {
      if (mounted) setState(() => _estimatesFailed = true);
    }
  }

  /// Reads the order and everything about it again without a spinner; a failed read keeps what is shown.
  Future<void> _refreshLive() async {
    await Future.wait([
      silently(widget.api.list, (orders) {
        final found = orders.where((o) => o.id == widget.order.id).firstOrNull;
        if (mounted && found != null) setState(() => _order = found);
      }),
      silently(() => widget.api.events(widget.order.id), (value) {
        if (!mounted) return;
        setState(() {
          _events = value;
          _failed = false;
        });
      }),
      silently(() => widget.api.estimates(widget.order.id), (value) {
        if (!mounted) return;
        setState(() {
          _estimates = value;
          _estimatesFailed = false;
        });
      }),
    ]);
    if (!mounted) return;
    await Future.wait([_loadExtras(), _loadSettlement(), _refreshDirect()]);
    if (mounted) setState(() => _revision++);
  }

  Future<void> _refreshDirect() async {
    final intent = _order.paymentIntentId;
    final api = _finance;
    if (intent == null || api == null) return;
    await silently(() => api.payment(intent), (d) {
      if (!mounted) return;
      final direct = d.payment.mode == 'direct' ? d : null;
      setState(() {
        _direct = direct;
        _directLoad = SynchronousFuture(direct);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: LiveTopics.orderDetail,
      bookingId: widget.order.id,
      onRefresh: _refreshLive,
      child: OrderV31Theme(builder: (context) => _screen(context, s)),
    );
  }

  Widget _screen(BuildContext context, Strings s) {
    final o = _order;
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      appBar: AppBar(centerTitle: phone, title: Text(o.orderNumber.isEmpty ? s['orderDetails'] : '${s['orderDetails']} №${o.orderNumber}')),
      body: LayoutBuilder(
        builder: (context, bounds) {
          final side = bounds.maxWidth >= 880 ? 24.0 : 16.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.4),
                child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(side, 12, side, 0), child: _head(context, s, o, bounds.maxWidth >= 880)),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Row(
                  spacing: phone ? 6 : 8,
                  children: phone ? _phoneTabs(context, s) : [for (var i = 0; i < _tabs.length; i++) _chip(s, i, _tabs[i].$2)],
                ),
              ),
              Expanded(child: _tabContent(s, o)),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(Strings s, int i, String label) => OrderChip31(
    key: Key('tab-${_tabs[i].$1}'),
    label: label.startsWith('odShort') ? WireStrings.of(context)[label] : s[label],
    selected: i == _tab,
    onTap: () => setState(() => _tab = i),
  );

  /// The phone frame (127:252021) draws four short tabs; the other three of the wide card stay behind «more».
  List<Widget> _phoneTabs(BuildContext context, Strings s) {
    const short = {'overview': 'odTabOverview', 'estimate': 'odShortEstimate', 'messages': 'odShortMessages', 'photos': 'odShortPhotos'};
    final rest = [
      for (var i = 0; i < _tabs.length; i++)
        if (!short.containsKey(_tabs[i].$1)) i,
    ];
    return [
      for (final id in short.keys) _chip(s, _tabs.indexWhere((t) => t.$1 == id), short[id]!),
      PopupMenuButton<int>(
        key: const Key('tab-rest'),
        onSelected: (i) => setState(() => _tab = i),
        itemBuilder: (_) => [for (final i in rest) PopupMenuItem(key: Key('tab-${_tabs[i].$1}'), value: i, child: Text(s[_tabs[i].$2]))],
        tooltip: WireStrings.of(context)['odTabRest'],
        icon: Icon(Icons.more_horiz, color: rest.contains(_tab) ? ZV31.of(context).primary : ZV31.of(context).ink),
      ),
    ];
  }

  /// Service, status and the operator's actions (Figma 127:248460). The app bar already carries the order number.
  Widget _head(BuildContext context, Strings s, ControlOrder o, bool wide) {
    final z = ZV31.of(context);
    final phone = MediaQuery.sizeOf(context).width < 600;
    final title = Text(
      phone || o.orderNumber.isEmpty ? o.serviceTitle : '${o.serviceTitle} · №${o.orderNumber}',
      key: const Key('detail-summary-title'),
      style: ZV31Text.section.copyWith(color: z.ink),
    );
    final tag = ZV31StatusTag(orderStatusLabel(s, o.status), tone: orderTone(o.status));
    // On a phone the actions close the overview instead.
    final actions = _actions == null || phone
        ? null
        : OrderActionsBar(orderId: o.id, status: o.status, slot: o.slot, api: _actions, onDone: () => Navigator.of(context).maybePop(true));
    return KeyedSubtree(
      key: const Key('detail-summary'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: phone
            ? Row(
                spacing: 8,
                children: [
                  Expanded(child: title),
                  tag,
                ],
              )
            : wide
            ? Row(
                spacing: 12,
                children: [
                  Expanded(child: title),
                  tag,
                  ?actions,
                ],
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [title, tag, ?actions]),
      ),
    );
  }

  Widget _tabContent(Strings s, ControlOrder o) => switch (_tabs[_tab].$1) {
    'estimate' => OrderEstimateTab(order: o, items: _estimates, failed: _estimatesFailed, onRetry: _loadEstimates),
    'specialist' => OrderSpecialistTab(order: o, extras: _extras, masterLocation: _masterView(o), profiles: _profiles, partners: _partners, orders: widget.api),
    'photos' => OrderPhotosTab(order: o, api: widget.api),
    'messages' =>
      _actions == null
          ? ZStateView(key: const Key('messages-blocked'), icon: Icons.chat_bubble_outline, title: s['odTabMessages'], message: s['odMessagesBlocked'])
          : OrderCommunicationsTab(orderId: o.id, api: _actions),
    'statuses' => OrderStatusesTab(order: o, events: _events, failed: _failed, onRetry: _load),
    'payment' => OrderPaymentTab(
      order: o,
      api: widget.api,
      finance: _finance,
      direct: _directLoad,
      revision: _revision,
      onChanged: () => setState(_loadDirect),
    ),
    _ => OrderOverviewTab(
      order: o,
      events: _events,
      extras: _extras,
      extrasError: _extrasError,
      settlement: _settlement,
      direct: _direct?.payment,
      onChat: _actions == null ? null : () => setState(() => _tab = _tabs.indexWhere((t) => t.$1 == 'messages')),
      masterLocation: _masterView(o),
      phoneActions: _actions == null
          ? null
          : OrderActionsBar(orderId: o.id, status: o.status, slot: o.slot, api: _actions, onDone: () => Navigator.of(context).maybePop(true), split: true),
    ),
  };

  Widget? _masterView(ControlOrder o) => _master == null ? null : OrderMasterLocation(key: ValueKey('master-${o.id}'), orderId: o.id, api: _master);
}
