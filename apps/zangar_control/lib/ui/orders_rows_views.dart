import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'amount_format.dart';
import 'localization/wire_strings.dart';
import 'localization/orders_v31_loc.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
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

String orderClientLabel(WireStrings w, OrderRowDto row) => row.clientName ?? w['ordClientNone'];

/// The status column of a row: the status tag, with the problem tag above it when the server flags the order.
class OrderRowStatus extends StatelessWidget {
  const OrderRowStatus({super.key, required this.row});
  final OrderRowDto row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final reason = !row.problem
        ? null
        : row.problemReason == null
        ? w['ordProblem']
        : w.wire('ordProblemReason', row.problemReason!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        if (reason != null)
          Tooltip(
            message: reason,
            child: Semantics(
              label: reason,
              child: ZV31StatusTag(
                orderV31Text(context, 'problem'),
                key: Key('order-problem-${row.id}'),
                tone: ZV31Tone.warning,
              ),
            ),
          ),
        ZV31StatusTag(orderStatusLabel(s, row.status), tone: orderTone(row.status)),
      ],
    );
  }
}

String _visitTime(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
String _visitDay(DateTime t) => '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}';

/// Narrow layout (Figma 127:246322): one grouped card, a row per order with the price and a chevron.
class OrderRowsCards extends StatelessWidget {
  const OrderRowsCards({super.key, required this.rows, required this.onOpen});
  final List<OrderRowDto> rows;
  final void Function(OrderRowDto row) onOpen;

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        OrderCard31(
          padding: const EdgeInsets.symmetric(vertical: 4),
          children: [
            for (final o in rows)
              InkWell(
                key: Key('order-${o.id}'),
                onTap: () => onOpen(o),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                            Text(
                              '${(o.orderNumber ?? '').isEmpty ? '' : '№${o.orderNumber} · '}${o.partnerName}',
                              style: muted,
                            ),
                            Text(
                              '${orderClientLabel(w, o)} · ${_visitDay(o.slot)} ${_visitTime(o.slot)}',
                              key: Key('order-client-${o.id}'),
                              style: muted,
                            ),
                            const SizedBox(height: 4),
                            OrderRowStatus(row: o),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(o.priceLabel, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                      ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Wide layout: the table of Figma 127:246210 — order, client, visit, status, sum. [selected] is the row shown in the
/// side panel.
class OrderRowsTable extends StatelessWidget {
  const OrderRowsTable({super.key, required this.rows, required this.onOpen, this.selected});
  final List<OrderRowDto> rows;
  final String? selected;
  final void Function(OrderRowDto row) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    Widget cell(int flex, List<Widget> children) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
    Widget line(String text, TextStyle style, {Key? key}) => Text(text, key: key, style: style);
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        OrderCard31(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: z.surfaceAlt,
                borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusCard)),
              ),
              child: Row(
                children: [
                  for (final (label, flex) in [
                    (orderV31Text(context, 'order'), 30),
                    (w['ordThClient'], 19),
                    (orderV31Text(context, 'visit'), 16),
                    (s['ordersThStatus'], 23),
                    (s['ordersThSum'], 15),
                  ])
                    cell(flex, [line(label, ZV31Text.captionStrong.copyWith(color: z.inkMuted))]),
                ],
              ),
            ),
            for (final o in rows) ...[
              Divider(height: 1, color: z.divider),
              Semantics(
                selected: o.id == selected,
                child: Material(
                  color: o.id == selected ? z.primarySoft : Colors.transparent,
                  child: InkWell(
                    key: Key('order-${o.id}'),
                    onTap: () => onOpen(o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          cell(30, [
                            line(o.serviceTitle, ZV31Text.bodyStrong.copyWith(color: z.ink)),
                            line(
                              '${(o.orderNumber ?? '').isEmpty ? '' : '№${o.orderNumber} · '}${o.partnerName}',
                              muted,
                            ),
                          ]),
                          cell(19, [
                            line(
                              orderClientLabel(w, o),
                              ZV31Text.body.copyWith(color: z.ink),
                              key: Key('order-client-${o.id}'),
                            ),
                          ]),
                          cell(16, [
                            line(_visitDay(o.slot), ZV31Text.bodyStrong.copyWith(color: z.ink)),
                            line(_visitTime(o.slot), muted),
                            if (orderTimeHint(w, o, CityTime.now()) case final hint?)
                              line(
                                hint,
                                muted.copyWith(color: o.problem ? z.dangerFg : z.inkMuted),
                                key: Key('order-hint-${o.id}'),
                              ),
                          ]),
                          cell(23, [OrderRowStatus(row: o)]),
                          cell(15, [line(o.priceLabel, ZV31Text.body.copyWith(color: z.ink))]),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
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
