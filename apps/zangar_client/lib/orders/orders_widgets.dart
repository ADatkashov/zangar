import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../account/account_widgets.dart' show AccountGlyph;
import '../booking/models.dart';
import '../checkout/checkout_common.dart' show priceLabel;
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import '../ui/strings_booking.dart' show formatDay, formatPrice, formatTime;
import 'card_date.dart';
import 'order_parts.dart';
import 'orders_models.dart';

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
ZV31StatusTag orderStatusTag(Strings s, BookingStatus status) {
  final tone = switch (status) {
    BookingStatus.completed => ZV31Tone.success,
    BookingStatus.declined => ZV31Tone.danger,
    BookingStatus.pending => ZV31Tone.warning,
    BookingStatus.cancelled => ZV31Tone.neutral,
    _ => ZV31Tone.info,
  };
  return ZV31StatusTag(statusText(s, status), tone: tone, showIcon: false);
}

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) => orderStatusTag(Strings.of(context), status);
}

/// The primary action of a screen; [compact] is the medium button that hugs its label.
class GradientPill extends StatelessWidget {
  const GradientPill({super.key, required this.label, required this.onPressed, this.compact = false, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final bool compact;
  final bool busy;

  @override
  Widget build(BuildContext context) => ZV31Button(label: label, onPressed: onPressed, loading: busy, medium: compact, expand: !compact);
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
    final z = ZV31.of(context);
    final labels = {OrdersTab.active: s['orTabActive'], OrdersTab.completed: s['orTabDone'], OrdersTab.cancelled: s['orTabCancelled']};
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: LayoutBuilder(builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          // A third of the width less padding and border.
          final third = box.maxWidth / 3 - 10;
          Widget label(OrdersTab t) {
            final style = ZV31Text.label.copyWith(color: t == current ? z.ink : z.inkMuted);
            if (wordsFit(context, [labels[t]!], ZV31Text.label, third)) {
              return Text(labels[t]!, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: style);
            }
            // A single long word shrinks rather than breaking in the middle.
            return FittedBox(fit: BoxFit.scaleDown, child: Text(labels[t]!, maxLines: 1, style: style));
          }

          Widget tab(OrdersTab t) => Semantics(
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
                    decoration: t == current ? BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusControl), border: Border.all(color: z.controlBorder)) : null,
                    child: label(t),
                  ),
                ),
              );
          // Large text: one above another once a word is wider than a third. At the normal size the frame's row
          // stays and only that word shrinks.
          if (scaler.scale(1) > 1 && !wordsFit(context, labels.values, ZV31Text.label, third)) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in OrdersTab.values) tab(t)]);
          }
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in OrdersTab.values) Expanded(child: tab(t))]),
          );
        }),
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
    final o = order;
    if (o.tab == OrdersTab.completed && o.completedAt != null) return s['orFinishedOn'].replaceAll('{d}', cardDay(s.lang, o.completedAt!));
    if (o.tab == OrdersTab.cancelled && o.cancelledAt != null) {
      return s[o.status == BookingStatus.declined ? 'orDeclinedOn' : 'orCancelledOn'].replaceAll('{d}', cardDay(s.lang, o.cancelledAt!));
    }
    return cardSlotText(s, o.slot, now: CityTime.now());
  }

  /// The muted lines under the title; null when the card has nothing to add.
  String? _meta(Strings s) {
    final o = order;
    final master = o.masterName?.trim() ?? ''; // a blank name is no master
    final review = o.review;
    final reason = o.cancelReason ?? '';
    final lines = [
      if (o.tab == OrdersTab.active) [master, o.address].where((t) => t.isNotEmpty).join(' · '),
      if (o.status == BookingStatus.pending && o.decisionDeadline != null) _decisionCountdownText(s, o.decisionDeadline!),
      if (o.tab == OrdersTab.completed)
        review == null ? master : '${s['orYourRating']}: ${s['orRatingOf'].replaceAll('{n}', '${review.rating}')} · ${review.published ? s['orReviewPublished'] : s['orReviewPending']}',
      if (o.tab == OrdersTab.cancelled)
        if (o.autoDeclined) s['orAutoDeclined'] else if (o.status == BookingStatus.cancelled) reason.isEmpty ? s['orNoReason'] : s['orReasonLine'].replaceAll('{r}', reason),
    ].where((t) => t.isNotEmpty);
    return lines.isEmpty ? null : lines.join('\n');
  }

  /// The shared card takes plain strings, so the key that says what the card shows wraps the card.
  Key? get _contentKey {
    final o = order;
    if (o.tab == OrdersTab.completed && o.finalPrice != null) return const Key('order-final-price');
    if (o.tab != OrdersTab.cancelled) return null;
    if (o.autoDeclined) return const Key('order-auto-declined');
    return o.status == BookingStatus.cancelled ? const Key('order-cancel-reason') : null;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final done = o.tab == OrdersTab.completed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Semantics(
        container: true,
        label: '${s['orNumber'].replaceAll('{n}', o.orderNumber)}, ${statusText(s, o.status)}, ${o.serviceTitle}',
        child: KeyedSubtree(
          key: _contentKey,
          child: ZV31OrderCard(
            key: Key('order-card-${o.id}'),
            status: orderStatusTag(s, o.status),
            time: _date(s),
            title: o.serviceTitle,
            price: done && o.finalPrice != null ? formatPrice(o.finalPrice! - o.discountTenge) : priceLabel(s, o.priceType, o.priceFrom),
            meta: _meta(s),
            actions: [if (done && o.review == null) ZV31Button(key: Key('order-rate-${o.id}'), label: s['orRate'], medium: true, onPressed: onRate)],
            onTap: onOpen,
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
    final z = ZV31.of(context);
    Widget bar(double width, double height) => Container(width: width, height: height, decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusTag)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [bar(120, 20), bar(220, 18), bar(180, 14)]),
        ),
      ),
    );
  }
}

/// "Нужна помощь?" row: links to the existing support channel (a request the team answers in the app).
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Padding(
      key: const Key('orders-help'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: ZV31ListRow(
        key: const Key('orders-help-button'),
        leading: AccountGlyph(icon: Icons.headset_mic_outlined, color: z.ink),
        title: s['orHelpTitle'],
        subtitle: s['orHelpSub'],
        onTap: onTap,
      ),
    );
  }
}

/// One thing the client liked: a V3.1 pill that stays a real checkbox for assistive technology.
class CheckChip extends StatelessWidget {
  const CheckChip({super.key, required this.chipKey, required this.label, required this.value, required this.onChanged});
  final Key chipKey;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => OrderPill(key: chipKey, label: label, selected: value, semanticsChecked: true, onTap: () => onChanged(!value));
}

/// Section title used on the history screen.
class OrderSectionTitle extends StatelessWidget {
  const OrderSectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 4), child: ZV31SectionHeader(title: text));
}

/// Announces a result to screen readers (used after actions that change the screen without moving focus).
void announce(BuildContext context, String message) {
  SemanticsService.sendAnnouncement(View.of(context), message, Directionality.of(context));
}
