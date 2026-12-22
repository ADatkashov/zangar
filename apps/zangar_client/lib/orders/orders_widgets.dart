import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../checkout/checkout_common.dart' show networkImage;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatPrice, formatTime;
import 'orders_models.dart';

const ordersGradient = [Color(0xFF4100DF), Color(0xFF692BFF)];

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

/// The order status as a badge: an icon and the text (colour never carries the meaning alone).
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = ZHomeColors.of(context);
    final (IconData icon, Color fg, Color bg) = switch (status) {
      BookingStatus.completed => (Icons.check_circle_rounded, dark ? const Color(0xFF6FE0A0) : const Color(0xFF0E7A45), dark ? const Color(0xFF12301F) : const Color(0xFFE2F6EA)),
      BookingStatus.cancelled || BookingStatus.declined => (Icons.cancel_rounded, dark ? const Color(0xFFFF9C9C) : const Color(0xFFB3261E), dark ? const Color(0xFF3A1717) : const Color(0xFFFCE8E6)),
      BookingStatus.pending => (Icons.schedule_rounded, dark ? const Color(0xFFFFD27A) : const Color(0xFF8A5300), dark ? const Color(0xFF3A2A0B) : const Color(0xFFFFF1D6)),
      _ => (Icons.autorenew_rounded, c.accent, c.accentSoft),
    };
    return Container(
      constraints: BoxConstraints(minHeight: u(56)),
      padding: EdgeInsets.symmetric(horizontal: u(20), vertical: u(8)),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(u(28))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: u(32), color: fg),
        SizedBox(width: u(8)),
        Flexible(child: Text(statusText(s, status), style: zHomeText(size: u(24), weight: FontWeight.w800, color: fg, height: 1.15))),
      ]),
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
            gradient: enabled ? const LinearGradient(colors: ordersGradient) : null,
            color: enabled ? null : c.dotIdle,
            borderRadius: BorderRadius.circular(u(compact ? 42 : 60)),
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

/// The three tabs: the selected one is the purple gradient pill; "Активные" carries the real count from the server.
class OrdersTabs extends StatelessWidget {
  const OrdersTabs({super.key, required this.current, required this.counts, required this.onSelected});
  final OrdersTab current;
  final OrderCounts counts;
  final ValueChanged<OrdersTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final labels = {OrdersTab.active: s['orTabActive'], OrdersTab.completed: s['orTabDone'], OrdersTab.cancelled: s['orTabCancelled']};
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Row(children: [
        for (final t in OrdersTab.values)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: t == OrdersTab.cancelled ? 0 : u(14)),
              child: Semantics(
                button: true,
                selected: t == current,
                label: t == OrdersTab.active ? '${labels[t]}, ${counts.active}' : labels[t],
                excludeSemantics: true,
                child: GestureDetector(
                  key: Key('orders-tab-${t.name}'),
                  onTap: () => onSelected(t),
                  child: Container(
                    constraints: BoxConstraints(minHeight: u(92)),
                    padding: EdgeInsets.symmetric(horizontal: u(10), vertical: u(10)),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: t == current ? const LinearGradient(colors: ordersGradient) : null,
                      color: t == current ? null : c.tile,
                      borderRadius: BorderRadius.circular(u(46)),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: Text(labels[t]!, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w800, color: t == current ? Colors.white : c.ink, height: 1.15))),
                      if (t == OrdersTab.active && counts.active > 0) ...[
                        SizedBox(width: u(8)),
                        Container(
                          key: const Key('orders-active-count'),
                          constraints: BoxConstraints(minWidth: u(40), minHeight: u(40)),
                          padding: EdgeInsets.symmetric(horizontal: u(10)),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: t == current ? Colors.white : c.accentSoft, borderRadius: BorderRadius.circular(u(20))),
                          child: Text('${counts.active}', style: zHomeText(size: u(24), weight: FontWeight.w800, color: c.accent)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Horizontal progress: a step is filled only when the server says it is done.
class StageTrack extends StatelessWidget {
  const StageTrack({super.key, required this.stages});
  final List<OrderStage> stages;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (stages.isEmpty) return const SizedBox.shrink();
    Widget dot(OrderStage st) {
      final size = u(44);
      if (st.done) {
        return Container(width: size, height: size, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: ordersGradient)), child: Icon(Icons.check_rounded, color: Colors.white, size: u(30)));
      }
      if (st.current) {
        // Ref 07: the current step is a filled marker with its own glyph (wrench/calendar).
        final icon = switch (st.code) {
          'work' => Icons.handyman_rounded,
          'master_waiting' || 'master_assigned' => Icons.calendar_month_outlined,
          'master_en_route' || 'master_arrived' => Icons.location_on_outlined,
          _ => Icons.schedule_rounded,
        };
        return Container(width: size, height: size, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: ordersGradient)), child: Icon(icon, color: Colors.white, size: u(26)));
      }
      return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: c.card, border: Border.all(color: c.dotIdle, width: u(4))));
    }

    String state(OrderStage st) => st.done ? s['orStageDone'] : st.current ? s['orStageCurrent'] : s['orStageUpcoming'];
    return Semantics(
      container: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < stages.length; i++)
          Expanded(
            child: Semantics(
              label: '${s['orStage_${stages[i].code}']}, ${state(stages[i])}',
              excludeSemantics: true,
              child: Column(children: [
                Row(children: [
                  Expanded(child: i == 0 ? const SizedBox() : Container(height: u(5), color: stages[i].done || stages[i].current ? c.accent : c.dotIdle)),
                  dot(stages[i]),
                  Expanded(child: i == stages.length - 1 ? const SizedBox() : Container(height: u(5), color: stages[i].done ? c.accent : c.dotIdle)),
                ]),
                SizedBox(height: u(10)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(4)),
                  child: Text(s['orStage_${stages[i].code}'], textAlign: TextAlign.center, style: zHomeText(size: u(22), weight: stages[i].current ? FontWeight.w800 : FontWeight.w600, color: stages[i].done || stages[i].current ? c.ink : c.hint, height: 1.2)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// One order in the list (screen №8).
/// Remaining decision time (server deadline, B1) as "Остаётся 24:10"; expired reads as expired.
String _decisionCountdownText(Strings s, DateTime deadline) {
  final remaining = deadline.difference(DateTime.now());
  if (remaining.isNegative || remaining == Duration.zero) return s['orDecisionExpired'];
  final mm = remaining.inMinutes.toString().padLeft(2, '0');
  final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');
  return '${s['orDecisionRemaining']} $mm:$ss';
}

class OrderCardView extends StatelessWidget {
  const OrderCardView({super.key, required this.order, required this.onOpen, required this.onRate});
  final OrderCardData order;
  final VoidCallback onOpen;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final o = order;
    final img = networkImage(o.imageUrl, cacheKey: 'order-${o.id}-${o.serviceId}');
    final done = o.tab == OrdersTab.completed;
    final cancelled = o.tab == OrdersTab.cancelled;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(26)),
      child: Semantics(
        container: true,
        label: '${s['orNumber'].replaceAll('{n}', o.orderNumber)}, ${statusText(s, o.status)}, ${o.serviceTitle}',
        child: Material(
          color: c.card,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(u(40)),
          child: InkWell(
            key: Key('order-card-${o.id}'),
            borderRadius: BorderRadius.circular(u(40)),
            onTap: onOpen,
            child: Ink(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.cardBorder)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: double.infinity,
                  color: c.accentSoft.withValues(alpha: 0.45),
                  padding: EdgeInsets.fromLTRB(u(32), u(18), u(32), u(18)),
                  child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: u(16), runSpacing: u(8), children: [
                    Text(s['orNumberShort'].replaceAll('{n}', o.orderNumber), style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.hint)),
                    OrderStatusBadge(status: o.status),
                  ]),
                ),
                Padding(padding: EdgeInsets.fromLTRB(u(32), u(22), u(32), u(32)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(u(26)),
                    child: SizedBox(width: u(170), height: u(200), child: ColoredBox(color: c.tile, child: img ?? Icon(Icons.home_repair_service_outlined, color: c.icon, size: u(60)))),
                  ),
                  SizedBox(width: u(26)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                      if (o.category != null && o.category!.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(4)), child: Text(o.category!, style: zHomeText(size: u(26), color: c.accent))),
                      SizedBox(height: u(10)),
                      _Line(Icons.calendar_today_outlined, intervalText(s, o.slot, o.slotEnd)),
                      SizedBox(height: u(6)),
                      _Line(Icons.location_on_outlined, o.address),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.hint, size: u(48)),
                ]),
                if (o.stages.isNotEmpty && o.tab == OrdersTab.active) ...[SizedBox(height: u(30)), StageTrack(stages: o.stages)],
                if (o.status == BookingStatus.pending && o.decisionDeadline != null) ...[
                  SizedBox(height: u(18)),
                  _Line(Icons.timer_outlined, _decisionCountdownText(s, o.decisionDeadline!)),
                ],
                if (done) ...[
                  SizedBox(height: u(24)),
                  Divider(color: c.cardBorder, height: 1),
                  SizedBox(height: u(20)),
                  if (o.completedAt != null) Text(s['orFinishedOn'].replaceAll('{d}', dateTimeText(s, o.completedAt!)), style: zHomeText(size: u(26), color: c.hint)),
                  if (o.finalPrice != null)
                    Padding(
                      padding: EdgeInsets.only(top: u(6)),
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${s['orFinalCost']}: ', style: zHomeText(size: u(28), color: c.hint)),
                          TextSpan(text: formatPrice(o.finalPrice!), style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.price)),
                        ]),
                        key: const Key('order-final-price'),
                      ),
                    ),
                  SizedBox(height: u(18)),
                  if (o.review == null)
                    Align(alignment: Alignment.centerLeft, child: GradientPill(key: Key('order-rate-${o.id}'), label: s['orRate'], compact: true, icon: Icons.star_rounded, onPressed: onRate))
                  else
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: u(12), runSpacing: u(6), children: [
                      Text('${s['orYourRating']}:', style: zHomeText(size: u(26), color: c.hint)),
                      Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 1; i <= 5; i++) Icon(i <= o.review!.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: u(36), color: const Color(0xFFF5A623))]),
                      Text(o.review!.published ? s['orReviewPublished'] : s['orReviewPending'], style: zHomeText(size: u(24), color: c.hint)),
                    ]),
                ],
                if (cancelled) ...[
                  SizedBox(height: u(24)),
                  Divider(color: c.cardBorder, height: 1),
                  SizedBox(height: u(20)),
                  if (o.cancelledAt != null) Text(s['orCancelledOn'].replaceAll('{d}', dateTimeText(s, o.cancelledAt!)), style: zHomeText(size: u(26), color: c.hint)),
                  if (o.autoDeclined)
                    Padding(
                      padding: EdgeInsets.only(top: u(6)),
                      child: Text(s['orAutoDeclined'], key: const Key('order-auto-declined'), style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink, height: 1.3)),
                    )
                  else if (o.status == BookingStatus.cancelled)
                    Padding(
                      padding: EdgeInsets.only(top: u(6)),
                      child: Text(o.cancelReason == null || o.cancelReason!.isEmpty ? s['orNoReason'] : s['orReasonLine'].replaceAll('{r}', o.cancelReason!), key: const Key('order-cancel-reason'), style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink, height: 1.3)),
                    ),
                ],
              ])),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: u(30), color: c.hint),
      SizedBox(width: u(10)),
      Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.hint, height: 1.25))),
    ]);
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
      padding: EdgeInsets.fromLTRB(u(40), u(10), u(40), u(30)),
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
              child: Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: u(110), color: i <= value ? const Color(0xFFF5A623) : ZHomeColors.of(context).dotIdle),
            ),
          ),
        ),
    ]);
  }
}

/// One independent, default-unchecked criterion of the review.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.rowKey, required this.label, required this.value, required this.onChanged});
  final Key rowKey;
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
        key: rowKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          constraints: BoxConstraints(minHeight: u(110)),
          padding: EdgeInsets.symmetric(horizontal: u(8), vertical: u(14)),
          child: Row(children: [
            Container(
              width: u(52),
              height: u(52),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(u(14)),
                gradient: value ? const LinearGradient(colors: ordersGradient) : null,
                color: value ? null : c.card,
                border: value ? null : Border.all(color: c.hint, width: u(3)),
              ),
              child: value ? Icon(Icons.check_rounded, color: Colors.white, size: u(38)) : null,
            ),
            SizedBox(width: u(24)),
            Expanded(child: Text(label, style: zHomeText(size: u(32), weight: FontWeight.w600, color: c.ink, height: 1.25))),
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
