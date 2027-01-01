import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../marketing/code_input.dart';
import '../ui/strings.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

/// The localised reason of a refused code; a network failure gets an honest general text.
String promoErrorKey(Object error) {
  if (error is! BookingApiException) return 'prErr_net';
  return switch (error.code) {
    'promo_not_found' || 'promo_inactive' || 'promo_funding_disabled' => 'prErr_not_found',
    'promo_expired' => 'prErr_expired',
    'promo_not_started' => 'prErr_not_started',
    'promo_limit_reached' || 'promo_user_limit_reached' || 'promo_budget_exhausted' => 'prErr_limit',
    'promo_min_order' || 'promo_no_discount' => 'prErr_min',
    'promo_wrong_partner' || 'promo_wrong_service' => 'prErr_scope',
    'promo_first_order' || 'promo_not_first_order' || 'promo_repeat_order' || 'promo_not_repeat_order' => 'prErr_new',
    'promo_price_not_fixed' => 'prErr_price',
    'promo_order_closed' || 'promo_order_paid' => 'prErr_closed',
    'payment_in_progress' => 'prErr_pay',
    'promo_rate_limited' => 'prErr_rate',
    'feature_disabled' => 'prErr_off',
    _ => 'prErr_net',
  };
}

/// Enter, apply or remove the promo code of one order. It shows only what the server reported and asks the
/// screen to re-read the amounts after every change.
class PromoCodeCard extends StatefulWidget {
  const PromoCodeCard({super.key, required this.api, required this.orderId, required this.options, required this.onChanged});

  final PromoApi api;
  final String orderId;
  final PaymentOptions options;
  final Future<void> Function() onChanged;

  /// Whether there is anything to show for this order.
  static bool visible(PaymentOptions? o) => o != null && (o.discountTenge > 0 || (o.promoCodes && o.amountTenge != null));

  @override
  State<PromoCodeCard> createState() => _PromoCodeCardState();
}

class _PromoCodeCardState extends State<PromoCodeCard> {
  final _code = TextEditingController();
  bool _busy = false;
  bool _entering = false;
  String? _errorKey;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await call();
      _code.clear();
      _entering = false;
    } on Object catch (e) {
      _errorKey = promoErrorKey(e);
    }
    // The request may have reached the server even when the answer was lost: show what it holds now.
    await widget.onChanged();
    if (mounted) setState(() => _busy = false);
  }

  void _apply() {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    final key = 'promo-${widget.orderId}-${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
    _act(() => widget.api.applyPromo(widget.orderId, code, key));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final o = widget.options;
    final applied = o.discountTenge > 0;
    // Collapsed until asked for: the payment action keeps its place (reference 09 has no code field).
    if (!applied && !_entering) {
      return PaymentCard(
        key: const Key('promo-card'),
        child: PaymentLink(key: const Key('promo-open'), label: s['prHave'], onTap: () => setState(() => _entering = true)),
      );
    }
    return PaymentCard(
      key: const Key('promo-card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (applied) ...[
          PaymentText(o.promoCode == null ? s['prDiscount'] : s['prApplied'].replaceFirst('{code}', o.promoCode!), key: const Key('promo-applied'), weight: FontWeight.w700),
          if (o.promoCodes) PaymentLink(key: const Key('promo-remove'), label: s['prRemove'], muted: true, onTap: _busy ? null : () => _act(() => widget.api.removePromo(widget.orderId))),
        ] else ...[
          TextField(
            key: const Key('promo-field'),
            controller: _code,
            autofocus: true,
            enabled: !_busy,
            inputFormatters: codeInputFormatters,
            textCapitalization: TextCapitalization.characters,
            maxLength: 40,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: s['prField'], counterText: ''),
            onSubmitted: (_) => _apply(),
          ),
          SizedBox(height: u(16)),
          ZSoftButton(buttonKey: const Key('promo-apply'), label: s['prApply'], onPressed: _busy ? null : _apply),
        ],
        if (_errorKey != null) ...[
          SizedBox(height: u(16)),
          Semantics(liveRegion: true, child: PaymentText(s[_errorKey!], key: const Key('promo-error'), size: 27, color: ZV31.of(context).dangerFg)),
        ],
      ]),
    );
  }
}
