import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'amount_format.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'strings.dart';
import 'v2_list.dart';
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

/// Narrow layout (Control Design V2): tile, number, service, client and time, price; status and specialist at the right.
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
    final muted = t.bodySmall?.copyWith(color: z.muted);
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
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconTile(icon: Icons.build_outlined),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text((o.orderNumber ?? '').isEmpty ? o.partnerName : o.orderNumber!, style: muted),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(o.serviceTitle, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            if (o.problem) OrderProblemMark(row: o),
                          ],
                        ),
                        Text(
                          '${orderClientLabel(w, o)} · ${_slotLabel(o.slot)}',
                          key: Key('order-client-${o.id}'),
                          style: muted,
                        ),
                        Text(o.priceLabel, style: t.titleSmall?.copyWith(color: z.primary, fontWeight: FontWeight.w800)),
                        ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                        if (o.specialistName != null) Text(o.specialistName!, style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Wide layout (from 960 px): the table card of Control Design V2 — number, service and client, specialist, time, status, sum.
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
    final muted = t.bodySmall?.copyWith(color: z.muted);
    Widget line(String text, {TextStyle? style, Key? key}) =>
        Text(text, key: key, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? t.bodyMedium);
    Widget head(String text, int flex, {TextAlign align = TextAlign.start}) => Expanded(
      flex: flex,
      child: Text(text, textAlign: align, style: muted?.copyWith(fontWeight: FontWeight.w600)),
    );
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl),
      children: [
        ZCard(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: Row(
                  children: [
                    head(s['ordersThNumber'], 16),
                    head('${s['ordersThService']} / ${w['ordThClient']}', 30),
                    head(s['ordersThSpecialist'], 22),
                    head(s['ordersThTime'], 18),
                    head(s['ordersThStatus'], 20),
                    head(s['ordersThSum'], 13, align: TextAlign.right),
                  ],
                ),
              ),
              for (final o in rows) ...[
                const Divider(height: 1),
                InkWell(
                  key: Key('order-${o.id}'),
                  onTap: () => onOpen(o),
                  child: Container(
                    color: o.problem ? z.danger.withValues(alpha: 0.05) : null,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 16,
                          child: Row(
                            children: [
                              if (o.problem) ...[OrderProblemMark(row: o), const SizedBox(width: 4)],
                              Flexible(child: line((o.orderNumber ?? '').isEmpty ? '—' : o.orderNumber!)),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 30,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              line(o.serviceTitle),
                              line(orderClientLabel(w, o), key: Key('order-client-${o.id}'), style: muted),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              line(o.specialistName ?? '—'),
                              if (o.specialistRating != null) SpecialistRating(rating: o.specialistRating!),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              line(_slotLabel(o.slot)),
                              if (orderTimeHint(w, o, CityTime.now()) case final hint?)
                                line(hint, key: Key('order-hint-${o.id}'), style: muted?.copyWith(color: o.problem ? z.danger : z.muted)),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 20,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                          ),
                        ),
                        Expanded(
                          flex: 13,
                          child: Text(o.priceLabel, textAlign: TextAlign.right, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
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
