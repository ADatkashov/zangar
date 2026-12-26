import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../service_area.dart';
import '../shell/scope.dart';
import '../ui/components.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime, weekdayShort;
import 'address_screen.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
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

  Future<void> _addPhoto() async {
    final s = Strings.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(key: const Key('photo-gallery'), leading: const Icon(Icons.photo_library_outlined), title: Text(s['coFromGallery']), onTap: () => Navigator.pop(ctx, PhotoSource.gallery)),
          ListTile(key: const Key('photo-camera'), leading: const Icon(Icons.photo_camera_outlined), title: Text(s['coFromCamera']), onTap: () => Navigator.pop(ctx, PhotoSource.camera)),
        ]),
      ),
    );
    if (source != null) await _c!.addPhoto(source);
  }

  Future<void> _pickTime() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _TimeSheet(controller: _c!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = _c!;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final u = context.hpx;
        final offer = c.offer;
        final problem = c.showErrors ? c.detailsProblem : null;
        final timeError = c.showErrors && c.slot == null ? s['coTimeRequired'] : (c.submitState == SubmitState.slotTaken ? s['coSlotTaken'] : null);
        return CheckoutStepFrame(
          pageKey: const Key('checkout-details'),
          step: 1,
          bar: ZCheckoutBar(label: s['coNext'], onPressed: c.restore == LoadState.loading ? null : _next),
          children: [
            if (c.restore == LoadState.failed) ...[CheckoutNote(s['coOffline'], action: s['coRetry'], onAction: c.start), SizedBox(height: u(20))],
            ZCheckoutServiceCard(
              title: offer.title,
              price: priceLabel(s, offer.priceType, offer.priceFromTenge),
              rating: serviceRating(s, offer),
              image: networkImage(offer.photoUrl),
            ),
            ZCheckoutSectionTitle(top: 22, s['coDateTime']),
            // Reference: two side-by-side pills (date | time), both opening the same picker sheet.
            Padding(
              padding: EdgeInsets.symmetric(horizontal: u(37)),
              child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ZPickerField(
                    key: const Key('checkout-date'),
                    icon: Icons.calendar_month_outlined,
                    text: c.slot == null ? s['coPickDate'] : dateLabel(s, c.slot!, c.today),
                    placeholder: c.slot == null,
                    onTap: _pickTime,
                  ),
                ),
                SizedBox(width: u(24)),
                Expanded(
                  child: ZPickerField(
                    key: const Key('checkout-time'),
                    icon: Icons.schedule_outlined,
                    text: c.slot == null ? s['coPickTime'] : timeRangeLabel(c.slot!, offer.slotMinutes),
                    placeholder: c.slot == null,
                    onTap: _pickTime,
                    errorText: timeError,
                  ),
                ),
              ],
            )),
            ZCheckoutSectionTitle(top: 22, s['coDescription']),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: u(37)),
              child: ZCheckoutTextArea(
                controller: _text,
                maxLength: maxDescription,
                minLines: 2,
                hint: s['coDescriptionHint'],
                onChanged: c.setDescription,
              ),
            ),
            ZCheckoutSectionTitle(top: 22, s['coPhotos'], hint: s['coOptional']),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: u(37)),
              child: Wrap(spacing: u(18), runSpacing: u(18), children: [
                for (final p in c.photos)
                  ZPhotoTile(
                    key: ValueKey('photo-${p.localId}'),
                    tileWidth: 210,
                    tileHeight: 150,
                    image: p.bytes != null ? Image.memory(p.bytes!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: _brokenImage) : Image.network(p.url!, fit: BoxFit.cover, errorBuilder: _brokenImage),
                    uploading: p.state == PhotoState.uploading,
                    failed: p.state == PhotoState.failed,
                    onRemove: () => c.removePhoto(p),
                    removeLabel: s['coRemovePhoto'],
                    onRetry: () => c.retryPhoto(p),
                    retryLabel: s['coRetryPhoto'],
                  ),
                if (c.photos.length < maxPhotos) ZAddPhotoTile(label: s['coAddPhoto'], tileWidth: 262, tileHeight: 150, onTap: _addPhoto),
              ]),
            ),
            if (problem == 'coPhotoFailed' || problem == 'coPhotosWait') CheckoutNote(s[problem!]),
            ZCheckoutSectionTitle(top: 22, s['coExtra']),
            ZCheckoutCard(children: [
              ZSwitchRow(key: const Key('urgent-row'), icon: Icons.verified_user_outlined, title: s['coUrgent'], subtitle: s['coUrgentSub'], value: c.urgent, onChanged: c.setUrgent),
              ZSwitchRow(key: const Key('materials-row'), icon: Icons.build_outlined, title: s['coMaterials'], subtitle: s['coMaterialsSub'], value: c.materialsNeeded, onChanged: c.setMaterials),
            ]),
          ],
        );
      },
    );
  }
}

Widget _brokenImage(BuildContext context, Object error, StackTrace? stack) => const Center(child: Icon(Icons.broken_image_outlined));

/// Day strip + the server's free slots of that day. A busy slot stays visible, marked.
class _TimeSheet extends StatelessWidget {
  const _TimeSheet({required this.controller});
  final CheckoutController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final today = c.today;
        final days = [for (var i = 0; i < bookingWindowDays; i++) DateTime(today.year, today.month, today.day + i)];
        final inStrip = days.contains(c.day);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(s['coTimeSheetTitle'], style: t.titleLarge),
            const SizedBox(height: ZSpace.md),
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(76) + 8,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: days.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: ZSpace.sm),
                itemBuilder: (_, i) {
                  if (i == days.length) {
                    return IconButton.outlined(
                      key: const Key('day-calendar'),
                      tooltip: s['coPickDate'],
                      icon: Icon(Icons.calendar_month_outlined, color: inStrip ? null : Theme.of(context).colorScheme.primary),
                      onPressed: () async {
                        final d = await showDatePicker(context: context, initialDate: c.day, firstDate: today, lastDate: DateTime(today.year, today.month, today.day + 90));
                        if (d != null) c.pickDay(d);
                      },
                    );
                  }
                  final d = days[i];
                  return DayChip(key: Key('day-$i'), weekday: weekdayShort(s.lang, d), day: '${d.day}', selected: d == c.day, onTap: () => c.pickDay(d));
                },
              ),
            ),
            if (!inStrip) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: Text(formatDay(s.lang, c.day), style: t.titleMedium)),
            const SizedBox(height: ZSpace.md),
            switch (c.slotsState) {
              LoadState.idle || LoadState.loading => const Row(key: Key('slots-loading'), children: [SkeletonBlock(width: 90, height: 56), SizedBox(width: 8), SkeletonBlock(width: 90, height: 56), SizedBox(width: 8), SkeletonBlock(width: 90, height: 56)]),
              LoadState.failed => StateMessage(key: const Key('slots-error'), icon: Icons.wifi_off, title: s['coSlotsFailed'], body: s['coOffline'], actionLabel: s['coRetry'], onAction: c.loadSlots),
              LoadState.ready => c.slots.isEmpty
                  ? Text(s['coNoSlots'], key: const Key('slots-empty'))
                  : LayoutBuilder(builder: (context, box) {
                      final w = (box.maxWidth - 2 * ZSpace.sm) / 3;
                      return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
                        for (final sl in c.slots)
                          SizedBox(
                            width: w,
                            child: TimeSlotChip(
                              key: Key('slot-${formatTime(sl.start)}'),
                              label: formatTime(sl.start),
                              selected: sl.start == c.slot && sl.available,
                              available: sl.available,
                              busyLabel: s['coSlotBusy'],
                              onTap: sl.available
                                  ? () {
                                      c.pickSlot(sl.start);
                                      Navigator.of(context).pop();
                                    }
                                  : null,
                            ),
                          ),
                      ]);
                    }),
            },
          ]),
        );
      },
    );
  }
}
