import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../marketing/growth_api.dart';
import '../marketing/promo_card.dart';
import '../ui/strings.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
import 'order_placed_screen.dart';

export 'checkout_routes.dart' show checkoutConfirmRoute;

Widget _broken(BuildContext context, Object error, StackTrace? stack) => const Center(child: Icon(Icons.broken_image_outlined));

/// Confirmation (reference 32): a single page without the stepper and with a centered title —
/// service card, address/date rows that jump back to their step, the still-editable task
/// description and photos (the controllers live in checkout state), the estimated-cost card
/// and the pinned send button. Submitting is unchanged: one flight, idempotent.
class CheckoutConfirmScreen extends StatefulWidget {
  const CheckoutConfirmScreen({super.key, required this.controller});
  final CheckoutController controller;

  @override
  State<CheckoutConfirmScreen> createState() => _CheckoutConfirmScreenState();
}

class _CheckoutConfirmScreenState extends State<CheckoutConfirmScreen> {
  CheckoutController get _c => widget.controller;
  late final _desc = TextEditingController(text: _c.description);

  @override
  void dispose() {
    _desc.dispose();
    _scroll.dispose();
    super.dispose();
  }

  final _scroll = ScrollController();

  Future<void> _confirm() async {
    final done = await _c.submit();
    if (!mounted) return;
    if (done == null) {
      ZHaptics.error();
      // The error note sits at the top of the list (always built); jump there so a failed
      // submit from the pinned bar is actually seen.
      if (_scroll.hasClients) {
        await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      return;
    }
    ZHaptics.success();
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(settings: const RouteSettings(name: 'checkout/placed'), builder: (_) => OrderPlacedScreen(result: done)),
      (route) => route.isFirst,
    );
  }

  void _edit(String route) => Navigator.of(context).popUntil((r) => r.settings.name == route || r.isFirst);

  void _priceInfo(String note) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));

  /// White rounded card without the inter-row dividers of [ZCheckoutCard] (section cards).
  Widget _plainCard(BuildContext context, {required Key cardKey, required List<Widget> children}) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      key: cardKey,
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(30)), border: Border.all(color: c.cardBorder, width: 1.2)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(30)),
        child: Column(children: children),
      ),
    );
  }

  Widget _cardHeader(BuildContext context, IconData icon, Widget title) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(28), u(24), u(28), 0),
      child: Row(children: [
        Icon(icon, size: u(44), color: c.accent),
        SizedBox(width: u(16)),
        Expanded(child: title),
      ]),
    );
  }

  /// Cost row: the price takes at most 45% of the row, so a big system font or a long translation wraps instead of overflowing.
  Widget _estimateRow(BuildContext context, Strings s, ServiceOffer offer) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return LayoutBuilder(
      builder: (context, box) => Row(children: [
        SizedBox(width: u(56), child: Icon(Icons.account_balance_wallet_outlined, size: u(46), color: c.icon)),
        SizedBox(width: u(22)),
        Expanded(child: Text(s['coEstimateCost'], style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.ink, height: 1.25))),
        InkWell(
          key: const Key('confirm-price-info'),
          onTap: () => _priceInfo(s['coPriceNote']),
          customBorder: const CircleBorder(),
          child: Padding(
            padding: EdgeInsets.all(u(8)),
            child: Icon(Icons.info_outline_rounded, size: u(40), color: c.hint),
          ),
        ),
        SizedBox(width: u(8)),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
          child: Text(priceLabel(s, offer.priceType, offer.priceFromTenge), key: const Key('confirm-estimate'), style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
        ),
      ]),
    );
  }

  Widget _navRow(BuildContext context, {required Key key, required IconData icon, required String label, required String value, required VoidCallback? onTap}) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: u(56), child: Icon(icon, size: u(46), color: c.icon)),
            SizedBox(width: u(22)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: zHomeText(size: u(23), color: c.hint, height: 1.2)),
                SizedBox(height: u(4)),
                Text(value, style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.ink, height: 1.3)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final u = context.hpx;
        final c = ZHomeColors.of(context);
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
          SubmitState.closed => s['hsClosedTitle'],
          _ => null,
        };
        final photoProblem = (_c.detailsProblem == 'coPhotoFailed' || _c.detailsProblem == 'coPhotosWait') ? _c.detailsProblem : null;
        return PopScope(
          canPop: !sending,
          child: CheckoutStepFrame(
            pageKey: const Key('checkout-confirm'),
            step: 3,
            title: s['coConfirmTitle'],
            showStepper: false,
            scrollController: _scroll,
            bar: ZCheckoutBar(label: sending ? s['coSending'] : s['coConfirmOrder'], busy: sending, onPressed: ready ? _confirm : null),
            children: [
              ZCheckoutServiceCard(inkPrice: true, title: offer.title, subtitle: offer.summary, price: priceLabel(s, offer.priceType, offer.priceFromTenge), image: networkImage(offer.photoUrl)),
              if (error != null) CheckoutNote(error, action: _c.submitState == SubmitState.failed ? s['coRetry'] : null, onAction: _c.submitState == SubmitState.failed ? _confirm : null),
              SizedBox(height: u(30)),
              ZCheckoutCard(children: [
                _navRow(
                  context,
                  key: const Key('confirm-address-row'),
                  icon: Icons.location_on_outlined,
                  label: s['coRowAddress'],
                  value: addressLines.isEmpty ? '—' : addressLines,
                  onTap: sending ? null : () => _edit(checkoutAddressRoute),
                ),
                _navRow(
                  context,
                  key: const Key('confirm-date-row'),
                  icon: Icons.calendar_month_outlined,
                  label: s['coRowWhen'],
                  value: _c.slot == null ? '—' : whenLabel(s, _c.slot!, offer.slotMinutes, _c.today),
                  onTap: sending ? null : () => _edit(checkoutDetailsRoute),
                ),
              ]),
              SizedBox(height: u(30)),
              _plainCard(
                context,
                cardKey: const Key('confirm-description-card'),
                children: [
                  _cardHeader(
                    context,
                    Icons.description_outlined,
                    Text(s['coTaskDescription'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(u(28), u(16), u(28), u(20)),
                    child: ZCheckoutTextArea(controller: _desc, maxLength: maxDescription, hint: s['coDescriptionHint'], onChanged: _c.setDescription, minLines: 2),
                  ),
                ],
              ),
              SizedBox(height: u(30)),
              _plainCard(
                context,
                cardKey: const Key('confirm-photos-card'),
                children: [
                  _cardHeader(
                    context,
                    Icons.photo_library_outlined,
                    Text.rich(TextSpan(children: [
                      TextSpan(text: s['coPhotos'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                      TextSpan(text: ' ${s['coOptional']}', style: zHomeText(size: u(26), color: c.hint, height: 1.2)),
                    ])),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(u(28), u(16), u(28), u(24)),
                    child: SizedBox(width: double.infinity, child: Wrap(spacing: u(18), runSpacing: u(18), children: [
                      for (final p in _c.photos)
                        ZPhotoTile(
                          key: ValueKey('photo-${p.localId}'),
                          tileWidth: 210,
                          tileHeight: 150,
                          image: p.bytes != null ? Image.memory(p.bytes!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: _broken) : Image.network(p.url!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: _broken),
                          uploading: p.state == PhotoState.uploading,
                          failed: p.state == PhotoState.failed,
                          onRemove: sending ? null : () => _c.removePhoto(p),
                          removeLabel: s['coRemovePhoto'],
                          onRetry: () => _c.retryPhoto(p),
                          retryLabel: s['coRetryPhoto'],
                        ),
                      if (_c.photos.length < maxPhotos)
                        ZAddPhotoTile(label: s['coAddPhoto'], tileWidth: 262, tileHeight: 150, onTap: sending ? null : () => _edit(checkoutDetailsRoute)),
                    ])),
                  ),
                ],
              ),
              if (photoProblem != null) CheckoutNote(s[photoProblem]),
              SizedBox(height: u(30)),
              _plainCard(
                context,
                cardKey: const Key('confirm-cost-card'),
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _estimateRow(context, s, offer),
                      SizedBox(height: u(8)),
                      Padding(
                        padding: EdgeInsets.only(left: u(78)),
                        child: Text(s['coPriceNote'], style: zHomeText(size: u(24), color: c.hint, height: 1.3)),
                      ),
                    ]),
                  ),
                ],
              ),
              // A code can only be previewed against a price the server knows.
              if (offer.priceType != 'negotiable' && offer.priceType != 'after_diagnostics')
                if (growthApiOf(context) case final growth?) PromoCodeCard(api: growth, serviceId: offer.id),
              CheckoutNote(s['coConfirmNote'], error: false),
            ],
          ),
        );
      },
    );
  }
}
