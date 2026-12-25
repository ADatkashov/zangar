import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import '../order_actions/order_actions_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'control_tabs.dart';
import 'order_actions_bar.dart';
import 'order_communications_tab.dart';
import 'order_detail_tabs.dart';
import 'order_estimate_tab.dart';
import 'order_overview_tab.dart';
import 'order_payment_tab.dart';
import 'order_presentation.dart';
import 'strings.dart';
import 'wired/derive.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order, required this.api, this.extrasApi, this.finance});

  /// Overrides the client derived from [api] (tests). Tells a direct payment from an online one.
  final FinanceApi? finance;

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

  late final OrderActionsApi? _actions = orderActionsOf(widget.api);
  List<AuditEvent>? _events;
  List<ControlEstimate>? _estimates;
  bool _failed = false;
  bool _estimatesFailed = false;
  int _tab = 0;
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
    final intent = widget.order.paymentIntentId;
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
    final intent = widget.order.paymentIntentId;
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = widget.order;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          o.orderNumber.isEmpty
              ? s['orderDetails']
              : '${s['orderDetails']} ${o.orderNumber}',
        ),
        actions: [
          if (o.orderNumber.isNotEmpty)
            IconButton(
              key: const Key('detail-copy-number'),
              tooltip: MaterialLocalizations.of(context).copyButtonLabel,
              icon: const Icon(Icons.copy_outlined),
              onPressed: () => Clipboard.setData(ClipboardData(text: o.orderNumber)),
            ),
          IconButton(
            key: const Key('detail-history'),
            icon: const Icon(Icons.history),
            tooltip: s['odTabStatuses'],
            onPressed: () => setState(() => _tab = _tabs.indexWhere((t) => t.$1 == 'statuses')),
          ),
          IconButton(
            key: const Key('detail-refresh'),
            icon: const Icon(Icons.refresh),
            tooltip: s['refresh'],
            onPressed: () {
              _load();
              _loadEstimates();
              _loadExtras();
              _loadSettlement();
              setState(_loadDirect);
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrderSummaryStrip(order: o),
          if (_actions != null)
            OrderActionsBar(
              orderId: o.id,
              status: o.status,
              slot: o.slot,
              api: _actions,
              onDone: () => Navigator.of(context).maybePop(true),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 0),
            child: UnderlineTabs(
              selected: _tabs[_tab].$1,
              onSelect: (id) => setState(() => _tab = _tabs.indexWhere((t) => t.$1 == id)),
              items: [for (final (id, label) in _tabs) TabItem(id, s[label])],
            ),
          ),
          Expanded(child: _tabContent(s, o)),
        ],
      ),
    );
  }

  Widget _tabContent(Strings s, ControlOrder o) => switch (_tabs[_tab].$1) {
    'estimate' => OrderEstimateTab(
      order: o,
      items: _estimates,
      failed: _estimatesFailed,
      onRetry: _loadEstimates,
      extras: _extras,
    ),
    'specialist' => OrderSpecialistTab(order: o),
    'photos' => OrderPhotosTab(order: o, api: widget.api),
    'messages' =>
      _actions == null
          ? ZStateView(
              key: const Key('messages-blocked'),
              icon: Icons.chat_bubble_outline,
              title: s['odTabMessages'],
              message: s['odMessagesBlocked'],
            )
          : OrderCommunicationsTab(orderId: o.id, api: _actions),
    'statuses' => OrderStatusesTab(
      events: _events,
      failed: _failed,
      onRetry: _load,
    ),
    'payment' => OrderPaymentTab(
      order: o,
      api: widget.api,
      extras: _extras,
      finance: _finance,
      direct: _directLoad,
      onChanged: () => setState(_loadDirect),
    ),
    _ => OrderOverviewTab(
      order: o,
      events: _events,
      extras: _extras,
      extrasError: _extrasError,
      settlement: _settlement,
      direct: _direct?.payment,
    ),
  };
}

/// Order number, creation time, status, sum and company at the top of the details.
class OrderSummaryStrip extends StatelessWidget {
  const OrderSummaryStrip({super.key, required this.order});

  final ControlOrder order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: ZCard(
        key: const Key('detail-summary'),
        child: Wrap(
          spacing: ZSpace.lg,
          runSpacing: ZSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // The AppBar already carries "Заказ <number>"; the strip leads with the service.
                  o.serviceTitle,
                  key: const Key('detail-summary-title'),
                  style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${s['odCreated']}: ${orderTimestamp(s, o.createdAt)}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            ),
            ZStatusBadge(
              kind: orderStatusKind(o.status),
              label: orderStatusLabel(s, o.status),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['odSum'], style: t.bodySmall?.copyWith(color: z.muted)),
                Text(
                  orderPrice(s, o),
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['odCompany'],
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
                Text(o.partnerName, style: t.bodyMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
