import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'details_screen.dart' show checkoutDetailsRoute;
import 'order_placed_screen.dart';
import 'address_screen.dart' show checkoutAddressRoute;

Widget _broken(BuildContext context, Object error, StackTrace? stack) => const Center(child: Icon(Icons.broken_image_outlined));

const checkoutConfirmRoute = 'checkout/confirm';

/// Step 4: everything the user entered, in one place; "Подтвердить заказ" creates the real order (single flight, idempotent).
class CheckoutConfirmScreen extends StatefulWidget {
  const CheckoutConfirmScreen({super.key, required this.controller});
  final CheckoutController controller;

  @override
  State<CheckoutConfirmScreen> createState() => _CheckoutConfirmScreenState();
}

class _CheckoutConfirmScreenState extends State<CheckoutConfirmScreen> {
  CheckoutController get _c => widget.controller;

  Future<void> _confirm() async {
    final done = await _c.submit();
    if (done == null || !mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(settings: const RouteSettings(name: 'checkout/placed'), builder: (_) => OrderPlacedScreen(result: done)),
      (route) => route.isFirst,
    );
  }

  void _edit(String route) => Navigator.of(context).popUntil((r) => r.settings.name == route || r.isFirst);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final u = context.hpx;
        final colors = ZHomeColors.of(context);
        final offer = _c.offer;
        final sending = _c.submitState == SubmitState.sending;
        final ready = _c.detailsProblem == null && _c.addressProblem == null;
        final addressLines = [
          _c.street.trim(),
          [
            if (_c.entrance.trim().isNotEmpty) '${s['coEntrance']} ${_c.entrance.trim()}',
            if (_c.floor.trim().isNotEmpty) '${s['coFloor']} ${_c.floor.trim()}',
            if (_c.apartment.trim().isNotEmpty) '${s['coApartment']} ${_c.apartment.trim()}',
          ].join(', '),
          _c.addressComment.trim(),
        ].where((e) => e.isNotEmpty).join('\n');
        final error = switch (_c.submitState) {
          SubmitState.failed => s['coSendFailed'],
          SubmitState.slotTaken => s['coSlotGone'],
          SubmitState.rejected => s['coInvalidOrder'],
          _ => null,
        };
        return PopScope(
          canPop: !sending,
          child: CheckoutStepFrame(
            pageKey: const Key('checkout-confirm'),
            step: 3,
            bar: ZCheckoutBar(label: sending ? s['coSending'] : s['coConfirmOrder'], busy: sending, onPressed: ready ? _confirm : null),
            children: [
              ZCheckoutServiceCard(title: offer.title, price: priceLabel(s, offer.priceType, offer.priceFromTenge), rating: serviceRating(s, offer), image: networkImage(offer.photoUrl)),
              SizedBox(height: u(30)),
              ZCheckoutCard(children: [
                ZSummaryRow(
                  icon: Icons.calendar_month_outlined,
                  label: s['coRowWhen'],
                  value: _c.slot == null ? '—' : whenLabel(s, _c.slot!, offer.slotMinutes, _c.today),
                  onChange: sending ? null : () => _edit(checkoutDetailsRoute),
                  changeLabel: s['coChange'],
                ),
                ZSummaryRow(
                  icon: Icons.location_on_outlined,
                  label: s['coRowAddress'],
                  value: addressLines.isEmpty ? '—' : addressLines,
                  onChange: sending ? null : () => _edit(checkoutAddressRoute),
                  changeLabel: s['coChange'],
                ),
                if (_c.description.trim().isNotEmpty)
                  ZSummaryRow(icon: Icons.notes_rounded, label: s['coRowDescription'], value: _c.description.trim(), onChange: sending ? null : () => _edit(checkoutDetailsRoute), changeLabel: s['coChange']),
                if (_c.photos.isNotEmpty)
                  ZSummaryRow(
                    icon: Icons.photo_library_outlined,
                    label: s['coRowPhotos'],
                    value: '${_c.photos.length}',
                    onChange: sending ? null : () => _edit(checkoutDetailsRoute),
                    changeLabel: s['coChange'],
                    extra: Wrap(spacing: u(12), runSpacing: u(12), children: [
                      for (final p in _c.photos)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(u(14)),
                          child: SizedBox(
                            width: u(110),
                            height: u(110),
                            child: p.bytes != null ? Image.memory(p.bytes!, fit: BoxFit.cover, errorBuilder: _broken) : Image.network(p.url!, fit: BoxFit.cover, errorBuilder: _broken),
                          ),
                        ),
                    ]),
                  ),
                ZSummaryRow(icon: Icons.bolt_outlined, label: s['coRowUrgent'], value: _c.urgent ? s['coUrgentYes'] : s['coUrgentNo'], onChange: sending ? null : () => _edit(checkoutDetailsRoute), changeLabel: s['coChange']),
                ZSummaryRow(
                  icon: Icons.shopping_cart_outlined,
                  label: s['coRowMaterials'],
                  value: _c.materialsNeeded ? s['coMaterialsYes'] : s['coMaterialsNo'],
                  onChange: sending ? null : () => _edit(checkoutDetailsRoute),
                  changeLabel: s['coChange'],
                ),
                ZSummaryRow(icon: Icons.payments_outlined, label: s['coRowPrice'], value: priceLabel(s, offer.priceType, offer.priceFromTenge), valueColor: colors.price),
              ]),
              CheckoutNote(s['coPriceNote'], error: false),
              CheckoutNote(s['coConfirmNote'], error: false),
              if (error != null) CheckoutNote(error, action: _c.submitState == SubmitState.failed ? s['coRetry'] : null, onAction: _c.submitState == SubmitState.failed ? _confirm : null),
            ],
          ),
        );
      },
    );
  }
}
