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

/// Requests waiting for a decision first, then open orders by day, then closed ones.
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

  final sections = <String, List<QueueItem>>{};
  for (final order in [
    ...orders.where((o) => o.status == OrderStatus.pending),
    ...orders.where((o) => o.status != OrderStatus.pending),
  ]) {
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
    padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.xs),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ZangarColors.of(context).muted)),
    ),
  );
}

/// Time, what and where, and one tag. The whole row opens the order, where it is decided and assigned.
class QueueRow extends StatelessWidget {
  const QueueRow({super.key, required this.order, required this.today, required this.onTap});
  final Order order;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: z.muted);
    String two(int n) => n.toString().padLeft(2, '0');
    final grouped = order.status != OrderStatus.pending && order.isOpen;
    final price = priceText(s, order);
    final details = [
      if (!grouped && !today) formatDay(s.lang, order.slot),
      order.specialistName ?? orderAddress(s, order),
      price ?? (order.specialistName == null ? null : orderAddress(s, order)),
    ].nonNulls.join(' · ');
    final category = cancelCategoryLabel(s, order);
    final time = Text('${two(order.slot.hour)}:${two(order.slot.minute)}', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800));
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(order.serviceTitle, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: ZSpace.xs / 2),
        Text(details, style: muted),
        if (order.cancelledBy != null)
          Text(cancelledByLabel(s, order), key: Key('order-cancelled-by-${order.id}'), style: t.bodySmall?.copyWith(color: z.danger)),
        if (category != null) Text(category, key: Key('order-cancel-category-${order.id}'), style: muted),
      ],
    );
    final tags = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (order.urgent) ...[
          ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
          const SizedBox(height: ZSpace.xs / 2),
        ],
        _tag(s),
      ],
    );
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return InkWell(
      key: Key('order-${order.id}'),
      onTap: onTap,
      // The number is not drawn, but it is read aloud and finds the row (search, DEV UI checks).
      child: Semantics(
        label: order.orderNumber.isEmpty ? null : order.orderNumber,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: ZSpace.md),
          padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: z.outline))),
          child: LayoutBuilder(
            // Three columns only while the title keeps a readable width at this text size.
            builder: (context, bounds) => bounds.maxWidth / textScale < 270
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [time, body, const SizedBox(height: ZSpace.xs), tags])
                : Row(
                    children: [
                      SizedBox(width: 60 * textScale, child: time),
                      Expanded(child: body),
                      const SizedBox(width: ZSpace.sm),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: tags),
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
          if (left <= Duration.zero) return ZStatusBadge(kind: ZStatusKind.danger, label: s['decisionExpired']);
          // Rounded up, so the last minute does not read as zero.
          final minutes = (left.inSeconds + 59) ~/ 60;
          final label = '$minutes ${s['minShort']}';
          return Semantics(
            label: '${s['decisionRemaining']} $label',
            excludeSemantics: true,
            child: ZStatusBadge(kind: minutes <= 10 ? ZStatusKind.danger : ZStatusKind.pending, label: label),
          );
        },
      );
    }
    if (order.status == OrderStatus.confirmed) {
      return ZStatusBadge(kind: ZStatusKind.pending, label: s['queueNoMaster']);
    }
    return ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status));
  }
}
