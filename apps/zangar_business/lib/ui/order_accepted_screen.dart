import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'queue_screen.dart' show priceText;
import 'strings.dart';

/// Ref 20: «Заказ принят» — shown after the ref-19 sheet confirms, with
/// the order facts and the two exits: assign the specialist (the picker
/// flow owns the rest) or return to the order.
class OrderAcceptedScreen extends StatelessWidget {
  const OrderAcceptedScreen({super.key, required this.order, required this.onAssign, this.onCall});
  final Order order;
  final Future<void> Function() onAssign;
  final Future<void> Function()? onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final price = priceText(s, order);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: dark
                ? const [Color(0xFF3B1470), Color(0xFF171023)]
                : const [Color(0xFF8B5CF6), Color(0xFFB79CFF), Color(0xFFFCF8FF)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            key: const Key('order-accepted-screen'),
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: const Key('accepted-close'),
                  tooltip: s['close'],
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8)),
                    ],
                  ),
                  child: const Icon(Icons.check, size: 52, color: Colors.white),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['acceptedTitle'],
                key: const Key('accepted-title'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['acceptedBody'].replaceAll('{number}', order.orderNumber),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: ZSpace.lg),
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 28),
                        ),
                        const SizedBox(width: ZSpace.md),
                        Expanded(
                          child: Text(
                            order.serviceTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (price != null)
                          Text(
                            price,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.md),
                    Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
                    const SizedBox(height: ZSpace.sm),
                    Row(
                      children: [
                        const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(formatSlotRange(s, order.slot, order.slotMinutes))),
                      ],
                    ),
                    const SizedBox(height: ZSpace.sm),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, color: Color(0xFF7025EF), size: 22),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(order.address)),
                      ],
                    ),
                    if (order.customerName != null) ...[
                      const SizedBox(height: ZSpace.sm),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, color: Color(0xFF7025EF), size: 22),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: '${s['customer']}: '),
                                  TextSpan(
                                    text: order.customerName!,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (onCall != null)
                            IconButton(
                              key: const Key('accepted-call'),
                              tooltip: s['callCustomer'],
                              onPressed: onCall,
                              icon: const Icon(Icons.call_outlined, color: Color(0xFF7025EF)),
                              style: IconButton.styleFrom(
                                backgroundColor: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.lg),
              FilledButton.icon(
                key: const Key('accepted-assign'),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await onAssign();
                },
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
                icon: const Icon(Icons.person_add_outlined),
                label: Text(s['assignExecutor']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('accepted-to-order'),
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
                child: Text(s['toOrder']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
