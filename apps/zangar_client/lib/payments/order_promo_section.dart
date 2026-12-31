import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_widgets.dart';
import 'payments_api.dart';
import 'promo_code_card.dart';

/// The promo code of an order on its own page, from the moment the price is agreed: the code, the discount
/// and what is left to pay, all as the server reports them. Nothing is shown when codes are not on offer.
class OrderPromoSection extends StatefulWidget {
  const OrderPromoSection({super.key, required this.api, required this.orderId, this.revision, this.onChanged});

  final PaymentsApi api;
  final String orderId;

  /// The order as last read; a new one re-reads the amounts.
  final Object? revision;
  final VoidCallback? onChanged;

  @override
  State<OrderPromoSection> createState() => _OrderPromoSectionState();
}

class _OrderPromoSectionState extends State<OrderPromoSection> {
  PaymentOptions? _options;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OrderPromoSection old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision || old.orderId != widget.orderId) _load();
  }

  Future<void> _load() async {
    if (widget.api is! PromoApi) return;
    try {
      final options = await widget.api.paymentOptions(widget.orderId);
      if (mounted) setState(() => _options = options);
    } on Object {
      // The payment screen loads it again and shows the failure with a retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final o = _options;
    if (api is! PromoApi || !PromoCodeCard.visible(o)) return const SizedBox.shrink();
    final s = Strings.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(45), u(24), u(45), 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PromoCodeCard(
          api: api as PromoApi,
          orderId: widget.orderId,
          options: o!,
          onChanged: () async {
            await _load();
            widget.onChanged?.call();
          },
        ),
        if (o.discountTenge > 0 && o.amountTenge != null) ...[
          SizedBox(height: u(12)),
          PaymentRow(s['prDiscount'], '−${formatPrice(o.discountTenge)}', key: const Key('promo-discount')),
          SizedBox(height: u(8)),
          PaymentRow(s['payTotal'], formatPrice(o.amountTenge!), strong: true, key: const Key('promo-payable')),
        ],
      ]),
    );
  }
}
