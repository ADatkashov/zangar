import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../order_actions/order_actions_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_actions_bar.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'orders_rows_views.dart';
import 'strings.dart';

/// The selected order beside the list (Figma 127:246210), drawn from the list row alone: nothing further is read until
/// the order card is opened. The tabs open the card on that tab.
class OrderSidePanel extends StatelessWidget {
  const OrderSidePanel({
    super.key,
    required this.row,
    required this.onOpen,
    required this.actions,
    required this.onChanged,
    this.banner = false,
  });

  /// The reason of a problem order in a warning block on top (the problem view) instead of a line at the bottom.
  final bool banner;

  final OrderRowDto row;

  /// Opens the order card; [tab] is its tab id.
  final void Function(String tab) onOpen;
  final OrderActionsApi? actions;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final o = row;
    String two(int v) => v.toString().padLeft(2, '0');
    final specialist = o.specialistName ?? s['noSpecialist'];
    return OrderCard31(
      key: const Key('orders-side-panel'),
      padding: EdgeInsets.zero,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    (o.orderNumber ?? '').isEmpty ? o.serviceTitle : '№${o.orderNumber}',
                    style: ZV31Text.title.copyWith(color: z.ink),
                  ),
                  o.problem
                      ? ZV31StatusTag(orderV31Text(context, 'problem'), tone: ZV31Tone.warning)
                      : ZV31StatusTag(orderStatusLabel(s, o.status), tone: orderTone(o.status)),
                ],
              ),
              const SizedBox(height: 4),
              Text([o.serviceTitle, ?o.city].join(' · '), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (banner && o.problem && o.problemReason != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusControl)),
                  child: Text(
                    orderV31Text(context, 'reason.${o.problemReason}'),
                    style: ZV31Text.captionStrong.copyWith(color: z.warningFg),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (tab, label) in [
                    ('overview', s['odTabOverview']),
                    ('estimate', orderV31Text(context, 'tab.estimate')),
                    ('payment', s['odTabPayment']),
                    ('messages', orderV31Text(context, 'tab.messages')),
                    ('photos', orderV31Text(context, 'tab.photos')),
                    ('statuses', s['odTabStatuses']),
                  ])
                    OrderChip31(
                      key: Key('panel-tab-$tab'),
                      label: label,
                      selected: tab == 'overview',
                      onTap: () => onOpen(tab),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              OrderLine31(w['ordThClient'], orderClientLabel(w, o)),
              OrderLine31(s['odCompany'], o.partnerName, valueColor: z.primary),
              OrderLine31(
                s['ordersThSpecialist'],
                specialist,
                trailing: o.specialistRating == null ? null : SpecialistRating(rating: o.specialistRating!),
              ),
              OrderLine31(s['ordersThAddress'], o.address),
              OrderLine31(
                orderV31Text(context, 'visit'),
                '${two(o.slot.day)}.${two(o.slot.month)}, ${two(o.slot.hour)}:${two(o.slot.minute)}',
              ),
              OrderLine31(s['odCost'], o.priceLabel),
              OrderLine31(s['ordersThStatus'], orderStatusLabel(s, o.status)),
              if (!banner && o.problem && o.problemReason != null) ...[
                const SizedBox(height: 4),
                Text(
                  orderV31Text(context, 'reason.${o.problemReason}'),
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              TextButton(
                key: const Key('orders-panel-open'),
                onPressed: () => onOpen('overview'),
                child: Text(orderV31Text(context, 'open')),
              ),
              if (actions != null)
                OrderActionsBar(
                  orderId: o.id,
                  status: o.status,
                  slot: o.slot,
                  api: actions!,
                  onDone: onChanged,
                  stacked: true,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
