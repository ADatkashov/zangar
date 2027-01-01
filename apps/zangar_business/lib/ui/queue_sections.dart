import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// One line of the order list: a section title or an order.
sealed class QueueEntry {}

class QueueHeading extends QueueEntry {
  QueueHeading(this.title);
  final String title;
}

class QueueItem extends QueueEntry {
  QueueItem(this.order, {required this.today});
  final Order order;

  /// Whether the row's section already says the day is today.
  final bool today;
}

/// Requests waiting for a decision first, then today, the coming days, unfinished earlier ones and the closed.
/// [orders] arrive sorted: open before closed, each by time.
List<QueueEntry> queueEntries(Strings s, List<Order> orders) {
  final now = CityTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime dayOf(Order o) => DateTime(o.slot.year, o.slot.month, o.slot.day);
  String section(Order o) {
    if (o.status == OrderStatus.pending) return s['queueDecide'];
    if (!o.isOpen) return s['queueClosed'];
    final day = dayOf(o);
    if (day == today) return s['todayWord'];
    return formatDay(s.lang, day);
  }

  int rank(Order o) {
    if (o.status == OrderStatus.pending) return 0;
    if (!o.isOpen) return 4;
    final day = dayOf(o);
    return day == today ? 1 : (day.isAfter(today) ? 2 : 3);
  }

  final sections = <String, List<QueueItem>>{};
  for (final order in [for (var r = 0; r <= 4; r++) ...orders.where((o) => rank(o) == r)]) {
    (sections[section(order)] ??= []).add(QueueItem(order, today: dayOf(order) == today));
  }
  return [
    for (final MapEntry(key: title, value: items) in sections.entries) ...[QueueHeading(title), ...items],
  ];
}

class QueueSectionTitle extends StatelessWidget {
  const QueueSectionTitle(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, ZSpace.xs),
    child: Semantics(
      header: true,
      child: Text(title, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
    ),
  );
}

/// Time, what and where, and one tag. The whole row opens the order, where it is decided and assigned.
class QueueRow extends StatelessWidget {
  const QueueRow({super.key, required this.order, required this.today, required this.onTap, this.dated = false});
  final Order order;
  final bool today;
  final VoidCallback onTap;

  /// No section names the day above the row, so the row does (unless it is today).
  final bool dated;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    String two(int n) => n.toString().padLeft(2, '0');
    final grouped = order.status != OrderStatus.pending && order.isOpen;
    final price = priceText(s, order);
    final details = [
      if ((dated || !grouped) && !today) formatDay(s.lang, order.slot),
      order.specialistName ?? orderAddress(s, order),
      price ?? (order.specialistName == null ? null : orderAddress(s, order)),
    ].nonNulls.join(' · ');
    final category = cancelCategoryLabel(s, order);
    final time = Text('${two(order.slot.hour)}:${two(order.slot.minute)}', style: ZV31Text.subtitle.copyWith(fontWeight: FontWeight.w700, color: z.ink));
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(order.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
        const SizedBox(height: ZSpace.xs / 2),
        // Urgency is part of the line: the row keeps one tag, its state.
        Text.rich(TextSpan(children: [
          if (order.urgent) TextSpan(text: '${s['urgentOrder']} · ', style: TextStyle(color: z.dangerFg, fontWeight: FontWeight.w600)),
          TextSpan(text: details),
        ]), style: muted),
        if (order.cancelledBy != null)
          Text(cancelledByLabel(s, order), key: Key('order-cancelled-by-${order.id}'), style: muted.copyWith(color: z.dangerFg)),
        if (category != null) Text(category, key: Key('order-cancel-category-${order.id}'), style: muted),
      ],
    );
    final tag = _tag(s);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return InkWell(
      key: Key('order-${order.id}'),
      onTap: onTap,
      // The number is not drawn, but it is read aloud and finds the row (search, DEV UI checks).
      child: Semantics(
        label: order.orderNumber.isEmpty ? null : order.orderNumber,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: z.divider))),
          child: LayoutBuilder(
            // Three columns only while the title keeps a readable width at this text size.
            builder: (context, bounds) => bounds.maxWidth / textScale < 270
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [time, body, const SizedBox(height: ZSpace.xs), tag])
                : Row(
                    children: [
                      SizedBox(width: 60 * textScale, child: time),
                      Expanded(child: body),
                      const SizedBox(width: ZSpace.sm),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: tag),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _tag(Strings s) {
    final deadline = order.canDecide ? order.decisionDeadline : null;
    if (deadline != null) {
      return DeadlineTicker(
        key: Key('order-decision-deadline-${order.id}'),
        deadline: deadline,
        builder: (context) {
          final left = deadline.difference(CityTime.now());
          if (left <= Duration.zero) return _QueueTag(kind: ZStatusKind.danger, label: s['decisionExpired']);
          // Rounded up, so the last minute does not read as zero.
          final minutes = (left.inSeconds + 59) ~/ 60;
          final label = '$minutes ${s['minShort']}';
          return Semantics(
            label: '${s['decisionRemaining']} $label',
            excludeSemantics: true,
            child: _QueueTag(kind: minutes <= 10 ? ZStatusKind.danger : ZStatusKind.pending, label: label),
          );
        },
      );
    }
    if (order.status == OrderStatus.confirmed) return _QueueTag(kind: ZStatusKind.pending, label: s['queueNoMaster']);
    if (order.status == OrderStatus.assigned) return _QueueTag(kind: ZStatusKind.confirmed, label: s['pillAssigned']);
    return _QueueTag(kind: kindOf(order.status), label: statusLabel(s, order.status));
  }
}

/// The compact filled status tag of the V3.1 order list.
class _QueueTag extends StatelessWidget {
  const _QueueTag({required this.kind, required this.label});
  final ZStatusKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (fg, bg) = switch (kind) {
      ZStatusKind.pending || ZStatusKind.declined => (z.warningFg, z.warningBg),
      ZStatusKind.confirmed => (z.onPrimarySoft, z.primarySoft),
      ZStatusKind.success => (z.successFg, z.successBg),
      ZStatusKind.neutral => (z.inkMuted, z.surfaceAlt),
      ZStatusKind.danger => (z.dangerFg, z.dangerBg),
    };
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ZStatusBadge.iconFor(kind), size: 14, color: fg),
            const SizedBox(width: 4),
            Flexible(child: Text(label, style: ZV31Text.captionStrong.copyWith(color: fg))),
          ]),
        ),
      ),
    );
  }
}
