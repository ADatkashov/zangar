import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/wire_strings.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// The head card of an order (Control Design V2): status and visit time, service, direction and company, cost, and the
/// client with the way to the order chat.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({super.key, required this.order, this.extras, this.onChat});

  final ControlOrder order;

  /// The client name; null until loaded or without the permission.
  final OrderExtras? extras;

  /// Opens the messages of the order; null when the server has no chat for the operator.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final muted = t.bodySmall?.copyWith(color: z.muted);
    final client = extras?.clientName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.36),
        child: SingleChildScrollView(
          child: ZCard(
            key: const Key('detail-summary'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                    Text(orderVisitTime(s, o), style: muted),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                // The AppBar already carries "Заказ <number>"; the card leads with the service.
                Text(o.serviceTitle, key: const Key('detail-summary-title'), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text('${s['directionHome']} · ${o.partnerName}', style: muted),
                const Divider(height: ZSpace.lg),
                Row(
                  children: [
                    Expanded(child: Text(s['odCost'], style: muted)),
                    Text(orderPrice(s, o), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
                const Divider(height: ZSpace.lg),
                Row(
                  children: [
                    OrderInitialAvatar(name: client, radius: 20, fontSize: 14),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(extras == null ? '—' : client ?? w['ordClientNone'], key: const Key('detail-summary-client'), style: t.titleSmall),
                          Text('${w['ordThClient']} · ${o.specialistName ?? s['noSpecialist']}', style: muted),
                        ],
                      ),
                    ),
                    if (onChat != null)
                      IconButton.filledTonal(
                        key: const Key('detail-summary-chat'),
                        tooltip: s['odTabMessages'],
                        onPressed: onChat,
                        icon: const Icon(Icons.chat_bubble_outline),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
