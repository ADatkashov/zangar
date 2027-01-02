import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../service_area.dart';
import '../shell/scope.dart';
import '../ui/components.dart' show SkeletonBlock;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime, weekdayShort;
import 'address_screen.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
import 'checkout_widgets.dart';
import 'photo_io.dart';
import 'scope.dart';

export 'checkout_routes.dart' show checkoutDetailsRoute;

/// Opens the checkout of [offer]: details, address, confirmation, order placed.
Future<void> openCheckout(BuildContext context, ServiceOffer offer) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: checkoutDetailsRoute), builder: (_) => CheckoutDetailsScreen(offer: offer)));

/// Step 2: date and time, description, photos, urgency, materials. The controller created here is shared with the later steps.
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
  final _text = TextEditingController();
  bool _textSynced = false;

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
    // The controller is shared with the later steps, which sit above this route; it is released once the frame that removes the flow is done.
    WidgetsBinding.instance.addPostFrameCallback((_) => c?.dispose());
    _text.dispose();
    super.dispose();
  }

  void _onChange() {
    final c = _c!;
    if (!_textSynced && c.restore == LoadState.ready) {
      _textSynced = true;
      _text.text = c.description;
    }
    final n = c.takeNotice();
    if (n != null && mounted) {
      final s = Strings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 'coPhotoLimit' ? s['coPhotoLimit'].replaceAll('{n}', '$maxPhotos') : s[n])));
    }
  }

  void _next() {
    final c = _c!;
    if (!c.tryDetails()) {
      ZHaptics.error();
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: checkoutAddressRoute), builder: (_) => CheckoutAddressScreen(controller: c)));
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
        final full = c.photos.length >= maxPhotos;
        return CheckoutPage(
          pageKey: const Key('checkout-details'),
          title: s['coTitle'],
          bar: CheckoutPriceBar(
            price: priceLabel(s, offer.priceType, offer.priceFromTenge),
            caption: c.slot == null ? s['coPickTime'] : whenLabel(s, c.slot!, offer.slotMinutes, c.today),
            label: s['coNext'],
            onPressed: c.restore == LoadState.loading ? null : _next,
          ),
          children: [
            if (c.restore == LoadState.failed) CheckoutNote(s['coOffline'], action: s['coRetry'], onAction: c.start),
            if (c.submitState == SubmitState.slotTaken)
              Semantics(liveRegion: true, child: ZV31Banner(tone: ZV31Tone.warning, glyph: ZV31Glyph.alert, title: s['coSlotTakenTitle'], text: s['coSlotTaken'])),
            CheckoutServiceRow(title: offer.title, master: offer.masterName, price: priceLabel(s, offer.priceType, offer.priceFromTenge), rating: rating, image: networkImage(offer.photoUrl)),
            _TimePicker(controller: c),
            if (c.showErrors && c.slot == null) CheckoutNote(s['coTimeRequired']),
            CheckoutSection(s['coDescription']),
            CheckoutDescription(controller: _text, maxLength: maxDescription, hint: s['coDescriptionHint'], onChanged: c.setDescription),
            CheckoutSection(s['coPhotos'], hint: s['coOptional']),
            if (c.photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in c.photos) CheckoutPhoto(key: ValueKey('photo-${p.localId}'), photo: p, onRemove: () => c.removePhoto(p), onRetry: () => c.retryPhoto(p)),
                ]),
              ),
            if (!full)
              Row(key: const Key('add-photo'), children: [
                Expanded(child: CheckoutPhotoSource(key: const Key('photo-camera'), label: s['coCamera'], onTap: () => c.addPhoto(PhotoSource.camera))),
                const SizedBox(width: 12),
                Expanded(child: CheckoutPhotoSource(key: const Key('photo-gallery'), label: s['coGallery'], onTap: () => c.addPhoto(PhotoSource.gallery))),
              ]),
            if (problem == 'coPhotoFailed' || problem == 'coPhotosWait') CheckoutNote(s[problem!]),
            CheckoutSection(s['coExtra']),
            CheckoutToggle(key: const Key('urgent-row'), title: s['coUrgent'], subtitle: s['coUrgentSub'], value: c.urgent, onChanged: c.setUrgent),
            const SizedBox(height: 8),
            CheckoutToggle(key: const Key('materials-row'), title: s['coMaterials'], subtitle: s['coMaterialsSub'], value: c.materialsNeeded, onChanged: c.setMaterials),
            Divider(color: z.divider, height: 16),
          ],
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
    final days = [for (var i = 0; i < bookingWindowDays; i++) DateTime(today.year, today.month, today.day + i)];
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CheckoutSection(
        s['coDateTime'],
        titleKey: const Key('checkout-time'),
        action: s['coPickDate'],
        actionKey: const Key('day-calendar'),
        onAction: () async {
          final d = await showDatePicker(context: context, initialDate: c.day, firstDate: today, lastDate: DateTime(today.year, today.month, today.day + 90));
          if (d != null) c.pickDay(d);
        },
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
      if (!days.contains(c.day)) Padding(padding: const EdgeInsets.only(top: 8), child: Text(formatDay(s.lang, c.day), style: ZV31Text.subtitle.copyWith(color: z.ink))),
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
