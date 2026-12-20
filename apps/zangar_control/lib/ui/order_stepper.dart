import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Ref 016 stepper derived from the audit events (times stay empty until the event exists).
class OrderStepper extends StatelessWidget {
  const OrderStepper({super.key, required this.order, required this.events});

  final ControlOrder order;
  final List<AuditEvent> events;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    DateTime? firstAt(Set<String> statuses) {
      for (final e in events) {
        if (statuses.contains(e.toStatus)) return e.at;
      }
      return null;
    }

    final steps = <(String, DateTime?, bool)>[
      (s['odCreated'], o.createdAt, true),
      (
        orderStatusLabel(s, 'assigned'),
        firstAt({'assigned'}),
        firstAt({
              'assigned',
              'accepted',
              'en_route',
              'arrived',
              'in_progress',
              'completed',
            }) !=
            null,
      ),
      (
        orderStatusLabel(s, 'in_progress'),
        firstAt({'accepted', 'en_route', 'arrived', 'in_progress'}),
        firstAt({
              'accepted',
              'en_route',
              'arrived',
              'in_progress',
              'completed',
            }) !=
            null,
      ),
      (
        orderStatusLabel(s, 'completed'),
        firstAt({'completed'}),
        o.status == 'completed',
      ),
    ];
    final currentIndex = o.status == 'completed'
        ? 3
        : const {
            'accepted',
            'en_route',
            'arrived',
            'in_progress',
          }.contains(o.status)
        ? 2
        : const {'assigned'}.contains(o.status)
        ? 1
        : 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < currentIndex || steps[i].$2 != null
                        ? orderAccent
                        : Colors.transparent,
                    border: Border.all(
                      color: i <= currentIndex ? orderAccent : z.outline,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    i < currentIndex ||
                            (i == currentIndex && steps[i].$2 != null)
                        ? Icons.check
                        : (i == currentIndex
                              ? Icons.play_arrow
                              : Icons.circle_outlined),
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  steps[i].$1,
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(
                    fontWeight: i == currentIndex
                        ? FontWeight.w700
                        : FontWeight.normal,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (steps[i].$2 != null)
                  Text(
                    '${steps[i].$2!.day.toString().padLeft(2, '0')}.${steps[i].$2!.month.toString().padLeft(2, '0')}, ${steps[i].$2!.hour.toString().padLeft(2, '0')}:${steps[i].$2!.minute.toString().padLeft(2, '0')}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
              ],
            ),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(top: 14),
                color: i < currentIndex ? orderAccent : z.outline,
              ),
            ),
        ],
      ],
    );
  }
}
