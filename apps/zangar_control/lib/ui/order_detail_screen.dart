import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../order_actions/order_actions_api.dart';
import '../orders/orders_api.dart';
import 'order_actions_bar.dart';
import 'order_communications_tab.dart';
import 'order_detail_tabs.dart';
import 'order_estimate_tab.dart';
import 'order_overview_tab.dart';
import 'order_payment_tab.dart';
import 'order_presentation.dart';
import 'strings.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order, required this.api});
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

  @override
  void initState() {
    super.initState();
    _load();
    _loadEstimates();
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
          IconButton(
            key: const Key('detail-refresh'),
            icon: const Icon(Icons.refresh),
            tooltip: s['refresh'],
            onPressed: () {
              _load();
              _loadEstimates();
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
          SizedBox(
            height: 54,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: Key('tab-${_tabs[i].$1}'),
                        label: Text(s[_tabs[i].$2]),
                        selected: _tab == i,
                        onSelected: (_) => setState(() => _tab = i),
                      ),
                    ),
                ],
              ),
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
    'payment' => OrderPaymentTab(order: o, api: widget.api),
    _ => OrderOverviewTab(order: o, events: _events),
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
