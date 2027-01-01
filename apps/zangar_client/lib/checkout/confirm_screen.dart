import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
import 'checkout_widgets.dart';
import 'order_placed_screen.dart';

export 'checkout_routes.dart' show checkoutConfirmRoute;

/// Confirmation (V3.1 styling; V3.1 draws the checkout as one screen and has no frame for this step):
/// the service, address/date rows that jump back to their step, the still-editable task
/// description and photos (the controllers live in checkout state), the estimated cost
/// and the docked send button. Submitting is unchanged: one flight, idempotent.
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final z = ZV31.of(context);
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
          SubmitState.slotTaken => s['coSlotGone'],
          SubmitState.rejected => s['coInvalidOrder'],
          SubmitState.closed => s['hsClosedTitle'],
          SubmitState.blocked => s['accountBlocked'],
          _ => null,
        };
        final photoProblem = (_c.detailsProblem == 'coPhotoFailed' || _c.detailsProblem == 'coPhotosWait') ? _c.detailsProblem : null;
        final price = priceLabel(s, offer.priceType, offer.priceFromTenge);
        return PopScope(
          canPop: !sending,
          child: CheckoutPage(
            pageKey: const Key('checkout-confirm'),
            title: s['coConfirmTitle'],
            scrollController: _scroll,
            bar: CheckoutPriceBar(label: sending ? s['coSending'] : s['coConfirmOrder'], busy: sending, onPressed: ready ? _confirm : null),
            children: [
              if (_c.submitState == SubmitState.failed) ...[
                Semantics(liveRegion: true, child: ZV31Banner(tone: ZV31Tone.warning, glyph: ZV31Glyph.alert, text: s['coSendFailed'])),
                Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: _confirm, child: Text(s['coRetry']))),
              ],
              CheckoutServiceRow(title: offer.title, summary: offer.summary, master: offer.masterName, price: price, image: networkImage(offer.photoUrl)),
              if (error != null) CheckoutNote(error),
              ZV31ListRow(
                key: const Key('confirm-address-row'),
                icon: ZV31Glyph.mapPin,
                title: s['coRowAddress'],
                subtitle: addressLines.isEmpty ? '—' : addressLines,
                onTap: sending ? null : () => _edit(checkoutAddressRoute),
              ),
              ZV31ListRow(
                key: const Key('confirm-date-row'),
                leading: _tile(z, Icons.calendar_today_outlined),
                title: s['coRowWhen'],
                subtitle: _c.slot == null ? '—' : whenLabel(s, _c.slot!, offer.slotMinutes, _c.today),
                onTap: sending ? null : () => _edit(checkoutDetailsRoute),
              ),
              CheckoutSection(s['coTaskDescription'], key: const Key('confirm-description-card')),
              CheckoutDescription(controller: _desc, maxLength: maxDescription, hint: s['coDescriptionHint'], onChanged: _c.setDescription),
              CheckoutSection(s['coPhotos'], key: const Key('confirm-photos-card'), hint: s['coOptional']),
              if (_c.photos.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in _c.photos) CheckoutPhoto(key: ValueKey('photo-${p.localId}'), photo: p, onRemove: sending ? null : () => _c.removePhoto(p), onRetry: () => _c.retryPhoto(p)),
                ]),
              if (_c.photos.length < maxPhotos)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: CheckoutPhotoSource(key: const Key('add-photo'), label: s['coAddPhoto'], onTap: sending ? null : () => _edit(checkoutDetailsRoute)),
                ),
              if (photoProblem != null) CheckoutNote(s[photoProblem]),
              const SizedBox(height: 8),
              Divider(color: z.divider),
              ConstrainedBox(
                key: const Key('confirm-cost-card'),
                constraints: const BoxConstraints(minHeight: 56),
                child: LayoutBuilder(
                  builder: (context, box) => Row(children: [
                    Expanded(child: Text(s['coEstimateCost'], style: ZV31Text.body.copyWith(color: z.ink))),
                    IconButton(
                      key: const Key('confirm-price-info'),
                      tooltip: s['coPriceNote'],
                      onPressed: () => _priceInfo(s['coPriceNote']),
                      icon: Icon(Icons.info_outline_rounded, color: z.inkMuted),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                      child: Text(price, key: const Key('confirm-estimate'), style: ZV31Text.section.copyWith(color: z.ink)),
                    ),
                  ]),
                ),
              ),
              Text(s['coPriceNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              CheckoutNote(s['coConfirmNote'], error: false),
            ],
          ),
        );
      },
    );
  }
}

Widget _tile(ZV31 z, IconData icon) => Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Icon(icon, size: 20, color: z.ink),
    );
