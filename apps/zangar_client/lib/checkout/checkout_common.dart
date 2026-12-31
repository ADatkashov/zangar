import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatDayShort, formatPrice, formatTime, weekdayShort;

/// Frame of one checkout step: the header, the 4-step indicator, the scrolling content and the pinned bottom bar.
class CheckoutStepFrame extends StatelessWidget {
  const CheckoutStepFrame({super.key, required this.pageKey, required this.step, required this.children, required this.bar, this.scrollController, this.physics, this.title, this.showStepper = true});
  final Key pageKey;

  /// 1 = details, 2 = address, 3 = confirmation (the service step is the screen the user came from).
  final int step;

  /// Header title override; null keeps the shared checkout title.
  final String? title;

  /// The confirmation step draws no stepper (reference 32) and centers its title.
  final bool showStepper;
  final List<Widget> children;
  final Widget bar;
  final ScrollController? scrollController;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      key: pageKey,
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: title ?? s['coTitle'], backLabel: s['detailsBack'], centerTitle: !showStepper, onBack: () => Navigator.of(context).maybePop()),
                if (showStepper) ZCheckoutStepper(labels: [s['coStepService'], s['coStepDetails'], s['coStepAddress'], s['coStepConfirm']], current: step),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    physics: physics,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(top: u(24), bottom: u(40)),
                    children: children,
                  ),
                ),
                bar,
              ]),
            );
          }),
        );
      }),
    );
  }
}

/// "от 6 000 ₸" / "6 000 ₸" / "Договорная" / "После диагностики": the price exactly as the server's snapshot or the offer says it.
String priceLabel(Strings s, String? type, int? tenge) {
  switch (type) {
    case 'negotiable':
      return s['coPriceNegotiable'];
    case 'after_diagnostics':
      return s['coPriceDiagnostics'];
    case 'fixed':
      return tenge == null ? s['coPriceNegotiable'] : formatPrice(tenge);
    default:
      return tenge == null ? s['coPriceNegotiable'] : s['priceFrom'].replaceAll('{p}', formatPrice(tenge));
  }
}

/// "11 дек · 14:00 – 15:00" in the city's wall-clock time.
String slotRangeLabel(Strings s, DateTime slot, int minutes) =>
    '${formatDay(s.lang, DateTime(slot.year, slot.month, slot.day))} · ${formatTime(slot)} – ${formatTime(slot.add(Duration(minutes: minutes)))}';

/// "Сегодня, 11 дек." / "Завтра, 12 дек." / "Пн, 16 дек.": the date half of [whenLabel], shown on its own pill in the reference.
String dateLabel(Strings s, DateTime slot, DateTime today) {
  final d = DateTime(slot.year, slot.month, slot.day);
  final diff = d.difference(today).inDays;
  final dayName = diff == 0 ? s['coToday'] : diff == 1 ? s['coTomorrow'] : weekdayShort(s.lang, d);
  return '$dayName, ${formatDayShort(s.lang, d)}';
}

/// "14:00 – 15:00": the time half of [whenLabel], shown on its own pill in the reference.
String timeRangeLabel(DateTime slot, int minutes) {
  final end = slot.add(Duration(minutes: minutes));
  return '${formatTime(slot)} – ${formatTime(end)}';
}

/// "Сегодня, 11 дек., 14:00 – 15:00" in the city's wall-clock time (reference 32's value format).
String whenLabel(Strings s, DateTime slot, int minutes, DateTime today) => '${dateLabel(s, slot, today)}, ${timeRangeLabel(slot, minutes)}';

/// Checkout service card rating: the reference shows the bare count ("4,9 (328)"), unlike the details screen's "328 отзывов".
Widget serviceRating(Strings s, ServiceOffer o, {double size = 28}) => ZServiceRating(
      rating: o.rating == null || (o.reviews ?? 0) == 0 ? null : ratingLabel(s.lang, o.rating!),
      reviews: (o.reviews ?? 0) == 0 ? s['detailsNoReviews'] : groupedNumber(o.reviews!),
      parenthesize: (o.reviews ?? 0) > 0,
      size: size,
    );

Widget? networkImage(String? url, {String? cacheKey}) =>
    url == null ? null : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox.shrink());

/// Inline error / hint line under a field.
class CheckoutNote extends StatelessWidget {
  const CheckoutNote(this.text, {super.key, this.error = true, this.action, this.onAction});
  final String text;
  final bool error;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final color = error ? refDangerSoft : c.hint;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(45), u(12), u(45), 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(text, style: zHomeText(size: u(26), color: color, height: 1.3))),
        if (action != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(action!, style: zHomeText(size: u(26), weight: FontWeight.w800, color: c.price))),
      ]),
    );
  }
}
