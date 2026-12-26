import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'amount_format.dart';
import 'localization/wire_strings.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'strings.dart';
import 'control_palette.dart';

extension OrderRowView on OrderRowDto {
  /// The order as the detail screen reads it. The row has no map point, specialist id, payment intent or price type, so those stay null.
  ControlOrder toOrder() => ControlOrder(
    id: id,
    status: status,
    serviceTitle: serviceTitle,
    partnerName: partnerName,
    specialistName: specialistName,
    slot: slot,
    street: street ?? '',
    apartment: apartment ?? '',
    createdAt: createdAt,
    orderNumber: orderNumber ?? '',
    priceFrom: priceFrom,
    currency: currency,
    city: city,
  );

  String get address {
    final a = apartment ?? '';
    final st = street ?? '';
    if (st.isEmpty) return city ?? '';
    return a.isEmpty || a == '-' ? st : '$st, $a';
  }

  String get priceLabel {
    final amount = priceFrom;
    if (amount == null) return '—';
    final symbol = currencySymbol(currency);
    return '${groupAmount(amount)} $symbol';
  }
}

/// Second line under the visit time (ref-164): problem, waiting for a specialist, or time left. Nothing is invented:
/// only the slot, the status and the server's problem flag are read.
String? orderTimeHint(WireStrings w, OrderRowDto row, DateTime now) {
  if (row.problem) return w['ordNeedsAttention'];
  const open = {'pending', 'confirmed', 'assigned', 'accepted'};
  if (!open.contains(row.status)) return null;
  if (row.specialistName == null) return w['ordAwaiting'];
  final left = row.slot.difference(now);
  if (left.isNegative || left.inHours >= 24) return null;
  final h = left.inHours;
  final m = left.inMinutes % 60;
  return w.count('ordStartsIn', h == 0 ? '$m ${w['ordMinShort']}' : '$h ${w['ordHourShort']} $m ${w['ordMinShort']}');
}

String _slotLabel(DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(t.day)}.${p(t.month)} ${p(t.hour)}:${p(t.minute)}';
}

/// Red marker of a problem order, with the reason (open dispute / overdue) as tooltip and as text for screen readers.
class OrderProblemMark extends StatelessWidget {
  const OrderProblemMark({super.key, required this.row});
  final OrderRowDto row;

  @override
  Widget build(BuildContext context) {
    if (!row.problem) return const SizedBox.shrink();
    final w = WireStrings.of(context);
    final z = ZangarColors.of(context);
    final reason = row.problemReason == null ? w['ordProblem'] : w.wire('ordProblemReason', row.problemReason!);
    return Tooltip(
      message: reason,
      child: Semantics(
        label: reason,
        child: Icon(Icons.warning_amber_rounded, key: Key('order-problem-${row.id}'), size: 18, color: z.danger),
      ),
    );
  }
}

String orderClientLabel(WireStrings w, OrderRowDto row) => row.clientName ?? w['ordClientNone'];

/// Narrow layout: one card per order with the client and the problem marker.
class OrderRowsCards extends StatelessWidget {
  const OrderRowsCards({super.key, required this.rows, required this.onOpen});
  final List<OrderRowDto> rows;
  final void Function(OrderRowDto row) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl),
      children: [
        for (final o in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZCard(
              key: Key('order-${o.id}'),
              onTap: () => onOpen(o),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: ZSpace.sm,
                    runSpacing: ZSpace.xs,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(o.serviceTitle, style: t.titleMedium)),
                          if (o.problem) ...[const SizedBox(width: 6), OrderProblemMark(row: o)],
                        ],
                      ),
                      ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    '${(o.orderNumber ?? '').isEmpty ? o.partnerName : '${o.orderNumber} · ${o.partnerName}'} · ${_slotLabel(o.slot)}',
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                  Text(
                    '${w['ordThClient']}: ${orderClientLabel(w, o)}',
                    key: Key('order-client-${o.id}'),
                    style: t.bodyMedium?.copyWith(color: o.clientName == null ? z.muted : null),
                  ),
                  if (o.address.isNotEmpty) Text(o.address, style: t.bodyMedium?.copyWith(color: z.muted)),
                  Text(o.priceLabel, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Wide layout (from 960 px): the reference table with the Client column and a problem marker beside the number.
class OrderRowsTable extends StatelessWidget {
  const OrderRowsTable({super.key, required this.rows, required this.onOpen});
  final List<OrderRowDto> rows;
  final void Function(OrderRowDto row) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget cell(String text, int flex, {TextAlign align = TextAlign.start, FontWeight? weight, Color? color}) => Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.bodyMedium?.copyWith(fontWeight: weight, color: color),
      ),
    );
    Widget head(String text, int flex, {TextAlign align = TextAlign.start}) => Expanded(
      flex: flex,
      child: Text(text, textAlign: align, style: t.bodySmall?.copyWith(color: z.muted, fontWeight: FontWeight.w600)),
    );
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['ordersThNumber'], 15),
              head(s['ordersThService'], 22),
              head(w['ordThClient'], 16),
              head(s['ordersThCompany'], 16),
              head(s['ordersThAddress'], 24),
              head(s['ordersThSpecialist'], 18),
              head(s['ordersThStatus'], 18),
              head(s['ordersThTime'], 17),
              head(s['ordersThSum'], 12, align: TextAlign.right),
              const SizedBox(width: 28),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final o in rows)
          InkWell(
            key: Key('order-${o.id}'),
            onTap: () => onOpen(o),
            child: Container(
              color: o.problem ? z.danger.withValues(alpha: 0.05) : null,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 15,
                    child: Row(
                      children: [
                        if (o.problem) ...[OrderProblemMark(row: o), const SizedBox(width: 4)],
                        Flexible(
                          child: Text(
                            (o.orderNumber ?? '').isEmpty ? '—' : o.orderNumber!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(o.serviceTitle, 22),
                  Expanded(
                    flex: 16,
                    child: Text(
                      orderClientLabel(w, o),
                      key: Key('order-client-${o.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyMedium?.copyWith(color: o.clientName == null ? z.muted : null),
                    ),
                  ),
                  cell(o.partnerName, 16),
                  Expanded(
                    flex: 24,
                    child: Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 15, color: z.muted),
                        const SizedBox(width: 4),
                        Expanded(child: Text(o.address.isEmpty ? '—' : o.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Row(
                      children: [
                        OrderInitialAvatar(name: o.specialistName, radius: 13, fontSize: 11),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.specialistName ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium),
                              if (o.specialistRating != null) SpecialistRating(rating: o.specialistRating!),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                    ),
                  ),
                  Expanded(
                    flex: 17,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_slotLabel(o.slot), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium),
                        if (orderTimeHint(w, o, DateTime.now()) case final hint?)
                          Text(
                            hint,
                            key: Key('order-hint-${o.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(color: o.problem ? z.danger : z.muted),
                          ),
                      ],
                    ),
                  ),
                  cell(o.priceLabel, 12, align: TextAlign.right, weight: FontWeight.w600),
                  SizedBox(width: 28, child: Icon(Icons.chevron_right, size: 18, color: z.muted)),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}

/// Star and average of the specialist's published reviews.
class SpecialistRating extends StatelessWidget {
  const SpecialistRating({super.key, required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.star, size: 13, color: controlAmber),
      const SizedBox(width: 2),
      Text(rating.toStringAsFixed(1), style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
