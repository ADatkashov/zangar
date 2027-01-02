import 'package:material_ui/material_ui.dart';

import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../support/support_api.dart';
import 'amount_format.dart';
import 'dispute_v31.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import 'order_detail_screen.dart';
import 'order_presentation.dart';
import 'orders_rows_views.dart';
import 'strings.dart';

/// Where the order of a support request is read: the request itself carries only its number.
typedef SupportOrderSource = ({ControlOrdersApi orders, OrdersPageApi page, FinanceApi finance});

abstract interface class SupportOrderProvider {
  SupportOrderSource? get orderSource;
}

SupportOrderSource? supportOrderSourceOf(SupportApi api) {
  if (api is SupportOrderProvider) return (api as SupportOrderProvider).orderSource;
  if (api is! HttpSupportApi) return null;
  return (
    orders: HttpControlOrdersApi(baseUrl: api.baseUrl, send: api.send),
    page: HttpOrdersPageApi(baseUrl: api.baseUrl, send: api.send),
    finance: HttpFinanceApi(baseUrl: api.baseUrl, send: api.send),
  );
}

/// The order of a request (Figma 127:245945): status, amount, payment and the way to the order. Without a readable order
/// only the number stays.
class SupportOrderBlock extends StatefulWidget {
  const SupportOrderBlock({super.key, required this.number, this.source});
  final String number;
  final SupportOrderSource? source;

  @override
  State<SupportOrderBlock> createState() => _SupportOrderBlockState();
}

class _SupportOrderBlockState extends State<SupportOrderBlock> {
  ControlOrder? _order;
  FinancePayment? _payment;
  bool _paymentRead = false;

  @override
  void initState() {
    super.initState();
    final source = widget.source;
    if (source == null || widget.number.isEmpty) return;
    _readOrder(source);
    _readPayment(source.finance);
  }

  Future<void> _readOrder(SupportOrderSource source) async {
    ControlOrder? order;
    try {
      order = (await source.orders.list()).where((o) => o.orderNumber == widget.number).firstOrNull;
    } on Object {
      // The paged lookup below still finds it.
    }
    try {
      // The plain list is capped: an older order is found by its number.
      order ??= (await source.page.page(query: widget.number)).items.where((o) => o.orderNumber == widget.number).firstOrNull?.toOrder();
    } on Object {
      // The number alone stays.
    }
    if (mounted) setState(() => _order = order);
  }

  Future<void> _readPayment(FinanceApi finance) async {
    try {
      final page = await finance.payments(q: widget.number);
      if (!mounted) return;
      setState(() {
        _payment = page.items.where((p) => p.orderNumber == widget.number).firstOrNull;
        _paymentRead = true;
      });
    } on Object {
      // Without finance access no payment row is drawn.
    }
  }

  void _open(ControlOrder order) {
    final source = widget.source!;
    final Object page = source.page;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(order: order, api: source.orders, extrasApi: page is OrderExtrasApi ? page : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final order = _order;
    final payment = _payment;
    return Column(
      key: const Key('support-order-info'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Heading('${s['supThOrder']} №${widget.number}'),
        if (order != null) ...[
          V31Line(s['supStatus'], orderStatusLabel(s, order.status)),
          V31Line(s['finThAmount'], payment != null ? formatTenge(payment.amountTenge) : orderPrice(s, order)),
          if (_paymentRead)
            V31Line(
              s['odTabPayment'],
              payment == null ? '—' : directAwareStatus(l, payment.status, mode: payment.mode, confirmedByRole: payment.confirmedByRole),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('support-open-order'),
              onPressed: () => _open(order),
              icon: const Icon(Icons.arrow_forward, size: 20),
              label: Text(s['supOpenOrder']),
            ),
          ),
        ],
      ],
    );
  }
}
