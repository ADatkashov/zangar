import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'growth_api.dart';

/// Codes are upper-case letters and digits; what the keyboard sends is normalised while typing.
final codeInputFormatters = <TextInputFormatter>[
  TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
  FilteringTextInputFormatter.deny(RegExp(r'\s')),
];

/// The localised reason of a refused code. Unknown codes and network failures get an honest general text.
String codeErrorText(Strings s, Object error) {
  if (error is! BookingApiException) return s['mktNoConnection'];
  if (error.code == 'promo_rate_limited') return s['mktErr_rate_limited'];
  const known = {
    'promo_not_found', 'promo_inactive', 'promo_not_started', 'promo_expired', 'promo_wrong_service', 'promo_wrong_partner',
    'promo_not_first_order', 'promo_not_repeat_order', 'promo_limit_reached', 'promo_user_limit_reached',
    'promo_budget_exhausted', 'promo_min_order', 'promo_no_discount', 'promo_price_not_fixed',
    'referral_not_found', 'referral_self', 'referral_not_new', 'referral_already_attached', 'feature_disabled',
  };
  return known.contains(error.code) ? s['mktErr_${error.code}'] : s['mktNoConnection'];
}

/// Promo code preview on the order confirmation. It only asks the server whether the code works for this service: the
/// payment amount ignores discounts (marketing matrix 4.3a), so nothing is reserved on the order and the card says so.
class PromoCodeCard extends StatefulWidget {
  const PromoCodeCard({super.key, required this.api, required this.serviceId});
  final GrowthApi api;
  final String serviceId;

  @override
  State<PromoCodeCard> createState() => _PromoCodeCardState();
}

class _PromoCodeCardState extends State<PromoCodeCard> {
  final _code = TextEditingController();
  PromoQuote? _quote;
  Object? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _edited(String _) => setState(() {
        _quote = null;
        _error = null;
      });

  Future<void> _check() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _quote = null;
      _error = null;
    });
    try {
      final quote = await widget.api.quotePromo(code, widget.serviceId);
      if (mounted && _code.text.trim() == code) setState(() => _quote = quote);
    } on Object catch (e) {
      if (mounted && _code.text.trim() == code) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final quote = _quote;
    return Container(
      key: const Key('confirm-promo-card'),
      margin: EdgeInsets.fromLTRB(u(37), u(30), u(37), 0),
      padding: EdgeInsets.all(u(28)),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(30)), border: Border.all(color: c.cardBorder, width: 1.2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.local_offer_outlined, size: u(44), color: c.accent),
          SizedBox(width: u(16)),
          Expanded(child: Text(s['mktPromoTitle'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2))),
        ]),
        SizedBox(height: u(30)),
        TextField(
          key: const Key('promo-field'),
          controller: _code,
          onChanged: _edited,
          onSubmitted: (_) => _check(),
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [...codeInputFormatters, LengthLimitingTextInputFormatter(40)],
          decoration: InputDecoration(labelText: s['mktPromoHint']),
        ),
        SizedBox(height: u(16)),
        OutlinedButton(
          key: const Key('promo-check'),
          onPressed: _busy || _code.text.trim().isEmpty ? null : _check,
          child: _busy
              ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: s['mktChecking']))
              : Text(s['mktPromoCheck']),
        ),
        if (_error != null)
          Padding(
            padding: EdgeInsets.only(top: u(14)),
            child: Semantics(liveRegion: true, child: Text(codeErrorText(s, _error!), key: const Key('promo-error'), style: zHomeText(size: u(26), weight: FontWeight.w600, color: Theme.of(context).colorScheme.error, height: 1.3))),
          ),
        if (quote != null) ...[
          SizedBox(height: u(16)),
          Semantics(
            liveRegion: true,
            child: Text(
              s[quote.indicative ? 'mktPromoValidFrom' : 'mktPromoValid'].replaceAll('{a}', formatPrice(quote.discountTenge)),
              key: const Key('promo-result'),
              style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink, height: 1.3),
            ),
          ),
          SizedBox(height: u(8)),
          Text(s['mktPromoNotApplied'], key: const Key('promo-not-applied'), style: zHomeText(size: u(24), color: c.hint, height: 1.35)),
        ],
      ]),
    );
  }
}
