import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../service_area.dart';
import '../shell/scope.dart';
import '../ui/components.dart' show SkeletonBlock;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime, weekdayShort;
import 'address_screen.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
import 'checkout_widgets.dart';
import 'description_screen.dart';
import 'order_placed_screen.dart';
import 'scope.dart';

export 'checkout_routes.dart' show checkoutDetailsRoute;

/// Opens the checkout of [offer]: one screen, then "order placed".
Future<void> openCheckout(BuildContext context, ServiceOffer offer) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: checkoutDetailsRoute), builder: (_) => CheckoutDetailsScreen(offer: offer)));

/// V3.1 127:103357: time, address, extras, description, payment and the send button on one screen. The controller created
/// here is shared with the address and description pages.
class CheckoutDetailsScreen extends StatefulWidget {
  const CheckoutDetailsScreen({super.key, required this.offer, this.controller});
  final ServiceOffer offer;

  /// Tests pass their own; the app lets the screen build it from the scopes.
  final CheckoutController? controller;

  @override
  State<CheckoutDetailsScreen> createState() => _CheckoutDetailsScreenState();
}

class _CheckoutDetailsScreenState extends State<CheckoutDetailsScreen> {
  CheckoutController? _c;
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    final book = BookingScope.of(context);
    final co = CheckoutScope.of(context);
    final c = widget.controller ??
        CheckoutController(
          offer: widget.offer,
          catalog: book.catalog,
          booking: book.api,
          api: co.api,
          picker: co.picker,
          uploader: co.uploader,
          location: co.location,
          addresses: ShellScope.of(context).addresses,
          now: book.now,
          lang: Strings.of(context).lang,
        );
    _c = c..addListener(_onChange);
    c.start();
  }

  @override
  void dispose() {
    final c = _c;
    if (c != null) {
      c.removeListener(_onChange);
      c.flushDraft(); // keeps the unfinished checkout on the server
    }
    // The controller is shared with the pages above this route; it is released once the frame that removes the flow is done.
    WidgetsBinding.instance.addPostFrameCallback((_) => c?.dispose());
    _scroll.dispose();
    super.dispose();
  }

  void _onChange() {
    final c = _c!;
    final n = c.takeNotice();
    if (n != null && mounted) {
      final s = Strings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 'coPhotoLimit' ? s['coPhotoLimit'].replaceAll('{n}', '$maxPhotos') : s[n])));
    }
  }

  Future<void> _send() async {
    final c = _c!;
    final details = c.tryDetails();
    if (!c.tryAddress() || !details) {
      ZHaptics.error();
      return;
    }
    final done = await c.submit();
    if (!mounted) return;
    if (done == null) {
      ZHaptics.error();
      // The error sits at the top of the list; jump there so a failed send from the pinned bar is seen.
      if (_scroll.hasClients) await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    ZHaptics.success();
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(settings: const RouteSettings(name: 'checkout/placed'), builder: (_) => OrderPlacedScreen(result: done)),
      (route) => route.isFirst,
    );
  }

  void _open(String route, Widget Function() page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(settings: RouteSettings(name: route), builder: (_) => page()));

  void _editAddress() {
    _c!.clearSubmitError();
    _open(checkoutAddressRoute, () => CheckoutAddressScreen(controller: _c!));
  }

  /// "Дом · ул. Абая, 24, кв. 18" and "Подъезд 2 · этаж 5".
  (String, String?) _address(Strings s, CheckoutController c) {
    final street = c.street.trim();
    if (street.isEmpty) return (s['coAddressPlaceholder'], null);
    final label = c.alreadySaved?.label.trim() ?? '';
    final title = [
      if (label.isNotEmpty && label != street.split(',').first.trim()) '$label · ',
      street,
      if (c.apartment.trim().isNotEmpty) ', ${s['coAptShort']} ${c.apartment.trim()}',
    ].join();
    final second = [
      if (c.entrance.trim().isNotEmpty) '${s['coEntrance']} ${c.entrance.trim()}',
      if (c.floor.trim().isNotEmpty) '${s['coFloor'].toLowerCase()} ${c.floor.trim()}',
      if (c.addressComment.trim().isNotEmpty) c.addressComment.trim(),
    ].join(' · ');
    return (title, second.isEmpty ? null : second);
  }

  String _described(Strings s, CheckoutController c) {
    final parts = [
      if (c.description.trim().isNotEmpty) c.description.trim().replaceAll(RegExp(r'\s+'), ' '),
      if (c.photos.isNotEmpty) s['coPhotoCount'].replaceAll('{n}', '${c.photos.length}'),
    ];
    if (parts.isEmpty) return s['coOptionalRow'];
    final text = parts.join(' · ');
    return text.length > 80 ? '${text.substring(0, 79)}…' : text;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = _c!;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final z = ZV31.of(context);
        final offer = c.offer;
        final problem = c.showErrors ? c.detailsProblem : null;
        final rating = offer.rating == null || (offer.reviews ?? 0) == 0 ? null : '${ratingLabel(s.lang, offer.rating!)} (${groupedNumber(offer.reviews!)})';
        final sending = c.submitState == SubmitState.sending;
        final price = priceLabel(s, offer.priceType, offer.priceFromTenge);
        final (street, place) = _address(s, c);
        final error = switch (c.submitState) {
          SubmitState.rejected => s['coInvalidOrder'],
          SubmitState.closed => s['hsClosedTitle'],
          SubmitState.blocked => s['accountBlocked'],
          _ => null,
        };
        return PopScope(
          canPop: !sending,
          child: CheckoutPage(
            pageKey: const Key('checkout-details'),
            title: s['coTitle'],
            scrollController: _scroll,
            bar: CheckoutPriceBar(
              price: price,
              caption: c.slot == null ? s['coPickTime'] : '${weekdayShort(s.lang, c.slot!)} ${formatDayShort(s.lang, c.slot!)} · ${formatTime(c.slot!)}',
              label: sending ? s['coSending'] : s['coConfirmOrder'],
              busy: sending,
              onPressed: c.restore == LoadState.loading ? null : _send,
            ),
            children: [
              if (c.restore == LoadState.failed) CheckoutNote(s['coOffline'], action: s['coRetry'], onAction: c.start),
              if (c.submitState == SubmitState.failed) ...[
                Semantics(liveRegion: true, child: ZV31Banner(tone: ZV31Tone.warning, glyph: ZV31Glyph.alert, text: s['coSendFailed'])),
                Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: _send, child: Text(s['coRetry']))),
              ],
              if (c.submitState == SubmitState.slotTaken)
                Semantics(liveRegion: true, child: ZV31Banner(tone: ZV31Tone.warning, glyph: ZV31Glyph.alert, title: s['coSlotTakenTitle'], text: s['coSlotTaken'])),
              if (error != null) CheckoutNote(error),
              CheckoutServiceRow(title: offer.title, master: offer.masterName, price: price, rating: rating, image: networkImage(offer.photoUrl)),
              _TimePicker(controller: c),
              if (c.showErrors && c.slot == null) CheckoutNote(s['coTimeRequired']),
              CheckoutSection(
                s['coAddressTitle'],
                action: c.street.trim().isEmpty ? null : s['coChange'],
                actionKey: const Key('checkout-address-change'),
                onAction: sending ? null : _editAddress,
              ),
              ZV31ListRow(key: const Key('checkout-address-row'), icon: ZV31Glyph.mapPin, title: street, subtitle: place, onTap: sending ? null : _editAddress),
              if (c.showErrors && c.addressProblem != null) CheckoutNote(s[c.addressProblem!]),
              CheckoutSection(s['coExtra']),
              CheckoutToggle(key: const Key('urgent-row'), title: s['coUrgent'], subtitle: s['coUrgentSub'], value: c.urgent, onChanged: c.setUrgent),
              const SizedBox(height: 8),
              CheckoutToggle(key: const Key('materials-row'), title: s['coMaterials'], subtitle: s['coMaterialsSub'], value: c.materialsNeeded, onChanged: c.setMaterials),
              Divider(color: z.divider, height: 16),
              ZV31ListRow(
                key: const Key('checkout-description-row'),
                icon: ZV31Glyph.pencil,
                title: s['coDescriptionRow'],
                subtitle: _described(s, c),
                onTap: sending ? null : () => _open(checkoutDescriptionRoute, () => CheckoutDescriptionScreen(controller: c)),
              ),
              if (problem == 'coPhotoFailed' || problem == 'coPhotosWait') CheckoutNote(s[problem!]),
              // Nothing to choose before the work is done, so the row is not tappable.
              ZV31ListRow(key: const Key('checkout-payment-row'), icon: ZV31Glyph.wallet, title: s['coPayAfter'], subtitle: s['coPayAfterSub']),
              const SizedBox(height: 8),
              Text(s['coTimeWish'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        );
      },
    );
  }
}

/// Day strip and the server's free slots of that day, inline. A busy slot stays visible, marked.
class _TimePicker extends StatelessWidget {
  const _TimePicker({required this.controller});
  final CheckoutController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final c = controller;
    final today = c.today;
    final days = [for (var i = 0; i < bookingHorizonDays; i++) DateTime(today.year, today.month, today.day + i)];
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CheckoutSection(
        s['coDateTime'],
        titleKey: const Key('checkout-time'),
      ),
      const SizedBox(height: 4),
      LayoutBuilder(
        key: const Key('checkout-date'),
        builder: (context, box) {
          // Six days fill the row, as drawn; a longer window or large text scrolls.
          final width = ((box.maxWidth - 5 * 3) / 6).clamp(48.0 * scale, 72.0 * scale);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < days.length; i++)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                  child: _Choice(
                    key: Key('day-$i'),
                    selected: days[i] == c.day,
                    radius: z.radiusControl,
                    width: width,
                    minHeight: 68,
                    onTap: () => c.pickDay(days[i]),
                    builder: (ink) => [
                      Text(weekdayShort(s.lang, days[i]), style: ZV31Text.caption.copyWith(color: ink)),
                      Text('${days[i].day}', style: ZV31Text.section.copyWith(color: ink)),
                    ],
                  ),
                ),
            ]),
          );
        },
      ),
      const SizedBox(height: 8),
      switch (c.slotsState) {
        LoadState.idle || LoadState.loading => const Row(key: Key('slots-loading'), children: [Expanded(child: SkeletonBlock(height: 48)), SizedBox(width: 10), Expanded(child: SkeletonBlock(height: 48)), SizedBox(width: 10), Expanded(child: SkeletonBlock(height: 48))]),
        LoadState.failed => CheckoutNote(s['coSlotsFailed'], key: const Key('slots-error'), action: s['coRetry'], onAction: c.loadSlots),
        LoadState.ready => c.slots.isEmpty
            ? Padding(
                key: const Key('slots-empty'),
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(children: [
                  CircleAvatar(radius: 40, backgroundColor: z.primarySoft, child: Icon(Icons.calendar_today_outlined, color: z.onPrimarySoft, size: 32)),
                  const SizedBox(height: 12),
                  Text(s['coNoSlotsTitle'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
                  const SizedBox(height: 4),
                  Text(s['coNoSlots'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                ]),
              )
            : LayoutBuilder(builder: (context, box) {
                final columns = scale > 1.3 ? (box.maxWidth < 360 && scale > 1.7 ? 2 : 3) : 4;
                final width = (box.maxWidth - (columns - 1) * 10) / columns;
                return Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final sl in c.slots)
                    _Choice(
                      key: Key('slot-${formatTime(sl.start)}'),
                      selected: sl.start == c.slot && sl.available,
                      radius: z.radiusFull,
                      width: width,
                      minHeight: 48,
                      onTap: sl.available ? () => c.pickSlot(sl.start) : null,
                      builder: (ink) => [
                        // 127:103357 marks a busy slot by the stroke alone; a screen reader still hears the word.
                        Text(formatTime(sl.start),
                            semanticsLabel: sl.available ? null : '${formatTime(sl.start)}, ${s['coSlotBusy']}',
                            style: ZV31Text.bodyStrong.copyWith(color: ink, decoration: sl.available ? null : TextDecoration.lineThrough)),
                      ],
                    ),
                ]);
              }),
      },
    ]);
  }
}

/// `V3/DayChip` and `V3/TimeSlot`: outlined, filled with the primary when chosen, greyed when not available.
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.selected, required this.radius, required this.width, required this.minHeight, required this.onTap, required this.builder});
  final bool selected;
  final double radius;
  final double width;
  final double minHeight;
  final VoidCallback? onTap;
  final List<Widget> Function(Color ink) builder;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final off = onTap == null;
    final ink = selected ? z.onPrimary : (off ? z.inkMuted : z.ink);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: selected || off ? BorderSide.none : BorderSide(color: z.controlBorder));
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: !off,
        child: Material(
          color: selected ? z.primary : (off ? z.disabledBg : z.surface),
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width, maxWidth: width, minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: builder(ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
