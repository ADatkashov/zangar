import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../booking/models.dart';
import '../checkout/checkout_common.dart' show priceLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatDayShort, formatPrice, formatTime;
import 'orders_models.dart';

const ordersGradient = [ZV2.primary, ZV2.primary];

String statusWire(BookingStatus s) => switch (s) {
      BookingStatus.enRoute => 'en_route',
      BookingStatus.inProgress => 'in_progress',
      _ => s.name,
    };

String statusText(Strings s, BookingStatus st) => s['orSt_${statusWire(st)}'];

/// "11 дек, 14:00 – 15:00" in the city's wall-clock time.
String intervalText(Strings s, DateTime start, DateTime? end) {
  final day = formatDay(s.lang, DateTime(start.year, start.month, start.day));
  return end == null ? '$day, ${formatTime(start)}' : '$day, ${formatTime(start)} – ${formatTime(end)}';
}

String dateTimeText(Strings s, DateTime d) => '${formatDay(s.lang, DateTime(d.year, d.month, d.day))}, ${formatTime(d)}';

/// The order status as a V3.1 tag: a tint and the word (colour never carries the meaning alone).
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = ZHomeColors.of(context);
    final (Color fg, Color bg) = switch (status) {
      BookingStatus.completed => dark ? (const Color(0xFF6FE0A0), const Color(0xFF12301F)) : (const Color(0xFF0E6B3D), const Color(0xFFE3F3E9)),
      BookingStatus.declined => dark ? (const Color(0xFFFF9C9C), const Color(0xFF3A1717)) : (const Color(0xFF9B1C1C), const Color(0xFFFBE9E9)),
      BookingStatus.pending => dark ? (const Color(0xFFFFD27A), const Color(0xFF3A2A0B)) : (const Color(0xFF8A3F00), const Color(0xFFFBEEDF)),
      BookingStatus.cancelled => (c.hint, c.tile),
      _ => (c.accent, c.accentSoft),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(statusText(s, status), style: zHomeText(size: 12, weight: FontWeight.w600, color: fg, height: 16 / 12)),
    );
  }
}

/// Primary pill with the brand gradient; disabled looks flat and never relies on colour alone (the label stays).
class GradientPill extends StatelessWidget {
  const GradientPill({super.key, required this.label, required this.onPressed, this.compact = false, this.busy = false, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final bool compact;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Container(
          constraints: BoxConstraints(minHeight: u(compact ? 84 : 120)),
          padding: EdgeInsets.symmetric(horizontal: u(compact ? 34 : 44), vertical: u(14)),
          decoration: BoxDecoration(
            color: enabled ? ZHomeColors.primary : c.dotIdle,
            borderRadius: BorderRadius.circular(u(28)),
          ),
          child: Row(mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (busy)
              SizedBox(width: u(36), height: u(36), child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
            else ...[
              if (icon != null) ...[Icon(icon, color: Colors.white, size: u(40)), SizedBox(width: u(12))],
              Flexible(child: Text(label, textAlign: TextAlign.center, style: zHomeText(size: u(compact ? 28 : 34), weight: FontWeight.w800, color: enabled ? Colors.white : c.hint, height: 1.2))),
            ],
          ]),
        ),
      ),
    );
  }
}

/// V3.1 segmented control of the three lists; the count of active orders is read out, not drawn.
class OrdersTabs extends StatelessWidget {
  const OrdersTabs({super.key, required this.current, required this.counts, required this.onSelected});
  final OrdersTab current;
  final OrderCounts counts;
  final ValueChanged<OrdersTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final labels = {OrdersTab.active: s['orTabActive'], OrdersTab.completed: s['orTabDone'], OrdersTab.cancelled: s['orTabCancelled']};
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(16)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final t in OrdersTab.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: t == current,
                  label: t == OrdersTab.active && counts.active > 0 ? '${labels[t]}, ${counts.active}' : labels[t],
                  excludeSemantics: true,
                  onTap: () => onSelected(t),
                  child: GestureDetector(
                    key: Key('orders-tab-${t.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(t),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.all(4),
                      alignment: Alignment.center,
                      decoration: t == current ? BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.hint)) : null,
                      child: Text(labels[t]!, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: zHomeText(size: 14, weight: FontWeight.w600, color: t == current ? c.ink : c.hint, height: 19 / 14)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// One order in the list (screen №8).
/// Remaining decision time (server deadline, B1) as "Остаётся 24:10"; expired reads as expired.
String _decisionCountdownText(Strings s, DateTime deadline) {
  final remaining = deadline.difference(CityTime.now());
  if (remaining.isNegative || remaining == Duration.zero) return s['orDecisionExpired'];
  final mm = remaining.inMinutes.toString().padLeft(2, '0');
  final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');
  return '${s['orDecisionRemaining']} $mm:$ss';
}

/// V3.1 order card: status and date, service and price, one muted line, then what the status needs.
class OrderCardView extends StatelessWidget {
  const OrderCardView({super.key, required this.order, required this.onOpen, required this.onRate});
  final OrderCardData order;
  final VoidCallback onOpen;
  final VoidCallback onRate;

  String _date(Strings s) {
    String day(DateTime d) => formatDayShort(s.lang, DateTime(d.year, d.month, d.day));
    final o = order;
    if (o.tab == OrdersTab.completed && o.completedAt != null) return s['orFinishedOn'].replaceAll('{d}', day(o.completedAt!));
    if (o.tab == OrdersTab.cancelled && o.cancelledAt != null) {
      return s[o.status == BookingStatus.declined ? 'orDeclinedOn' : 'orCancelledOn'].replaceAll('{d}', day(o.cancelledAt!));
    }
    return dateTimeText(s, o.slot);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final o = order;
    final done = o.tab == OrdersTab.completed;
    final muted = zHomeText(size: 13, color: c.hint, height: 18 / 13);
    final title = zHomeText(size: 16, weight: FontWeight.w600, color: c.ink, height: 22 / 16);
    final price = done && o.finalPrice != null ? formatPrice(o.finalPrice! - o.discountTenge) : priceLabel(s, o.priceType, o.priceFrom);
    Widget line(String text, {Key? key}) => Padding(padding: const EdgeInsets.only(top: 8), child: Text(text, key: key, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted));
    final master = o.masterName?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Semantics(
        container: true,
        label: '${s['orNumber'].replaceAll('{n}', o.orderNumber)}, ${statusText(s, o.status)}, ${o.serviceTitle}',
        child: Material(
          color: c.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: c.cardBorder)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('order-card-${o.id}'),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                  OrderStatusBadge(status: o.status),
                  Text(_date(s), style: zHomeText(size: 13, weight: FontWeight.w600, color: c.ink, height: 18 / 13)),
                ]),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(o.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: title)),
                  const SizedBox(width: 12),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: Text(price, key: done && o.finalPrice != null ? const Key('order-final-price') : null, textAlign: TextAlign.end, style: title)),
                ]),
                if (o.tab == OrdersTab.active) line([master, o.address].where((t) => t.isNotEmpty).join(' · ')),
                if (o.status == BookingStatus.pending && o.decisionDeadline != null) line(_decisionCountdownText(s, o.decisionDeadline!)),
                if (done && o.review != null)
                  line('${s['orYourRating']}: ${s['orRatingOf'].replaceAll('{n}', '${o.review!.rating}')} · ${o.review!.published ? s['orReviewPublished'] : s['orReviewPending']}'),
                if (done && o.review == null) ...[
                  if (master.isNotEmpty) line(master),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: Key('order-rate-${o.id}'),
                    onPressed: onRate,
                    style: FilledButton.styleFrom(backgroundColor: ZHomeColors.primary, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: Text(s['orRate'], textAlign: TextAlign.center, style: zHomeText(size: 16, weight: FontWeight.w600, color: Colors.white)),
                  ),
                ],
                if (o.tab == OrdersTab.cancelled)
                  if (o.autoDeclined)
                    line(s['orAutoDeclined'], key: const Key('order-auto-declined'))
                  else if (o.status == BookingStatus.cancelled)
                    line(o.cancelReason == null || o.cancelReason!.isEmpty ? s['orNoReason'] : s['orReasonLine'].replaceAll('{r}', o.cancelReason!), key: const Key('order-cancel-reason')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card-shaped placeholder while the first page loads (static: no motion at all, so it is also the reduced-motion version).
class OrderSkeleton extends StatelessWidget {
  const OrderSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget bar(double w, double h) => Container(width: u(w), height: u(h), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(12))));
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(26)),
      child: Container(
        padding: EdgeInsets.all(u(32)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          bar(320, 32),
          SizedBox(height: u(24)),
          Row(children: [
            Container(width: u(170), height: u(170), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(26)))),
            SizedBox(width: u(26)),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(360, 30), SizedBox(height: u(14)), bar(260, 24), SizedBox(height: u(14)), bar(300, 24)]),
          ]),
          SizedBox(height: u(30)),
          bar(700, 20),
        ]),
      ),
    );
  }
}

/// "Нужна помощь?" block: links to the existing support channel (a request the team answers in the app).
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Semantics(
        button: true,
        label: s['orHelpButton'],
        child: Material(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(u(36)),
          child: InkWell(
            key: const Key('orders-help-button'),
            borderRadius: BorderRadius.circular(u(36)),
            onTap: onTap,
            child: Padding(
              key: const Key('orders-help'),
              padding: EdgeInsets.symmetric(horizontal: u(34), vertical: u(30)),
              child: Row(children: [
                Icon(Icons.headset_mic_outlined, color: c.accent, size: u(60)),
                SizedBox(width: u(26)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['orHelpTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                    SizedBox(height: u(4)),
                    Text(s['orHelpSub'], style: zHomeText(size: u(24), color: c.hint, height: 1.3)),
                  ]),
                ),
                SizedBox(width: u(16)),
                Icon(Icons.chevron_right_rounded, color: c.ink, size: u(48)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Five interactive stars. Empty until the user chooses; each star is a labelled radio-like button with a 48 dp target.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var i = 1; i <= 5; i++)
        Semantics(
          button: true,
          selected: i == value,
          label: '${s['rvStarLabel'].replaceAll('{n}', '$i')}, ${s['rvStar$i']}',
          excludeSemantics: true,
          child: GestureDetector(
            key: Key('star-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: u(10), vertical: u(10)),
              child: Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: u(96), color: i <= value ? refStar : ZHomeColors.of(context).dotIdle),
            ),
          ),
        ),
    ]);
  }
}

/// One thing the client liked: a V2 chip that stays a real checkbox for assistive technology.
class CheckChip extends StatelessWidget {
  const CheckChip({super.key, required this.chipKey, required this.label, required this.value, required this.onChanged});
  final Key chipKey;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Semantics(
      container: true,
      checked: value,
      label: label,
      onTap: () => onChanged(!value),
      excludeSemantics: true,
      child: GestureDetector(
        key: chipKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          constraints: BoxConstraints(minHeight: u(92) < 48 ? 48 : u(92)),
          padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(14)),
          decoration: BoxDecoration(
            color: value ? ZHomeColors.primary : c.card,
            borderRadius: BorderRadius.circular(u(46)),
            border: Border.all(color: value ? ZHomeColors.primary : c.cardBorder),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(label, style: zHomeText(size: u(28), weight: FontWeight.w600, color: value ? Colors.white : c.ink, height: 1.25))),
          ]),
        ),
      ),
    );
  }
}

/// Section title used on the history and review screens.
class OrderSectionTitle extends StatelessWidget {
  const OrderSectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(45), u(34), u(45), u(16)),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(text, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.2)))),
        ?trailing,
      ]),
    );
  }
}

/// Announces a result to screen readers (used after actions that change the screen without moving focus).
void announce(BuildContext context, String message) {
  SemanticsService.sendAnnouncement(View.of(context), message, Directionality.of(context));
}
