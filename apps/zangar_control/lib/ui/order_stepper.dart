import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Statuses a visit goes through; `pending` and `confirmed` are both the new order.
const _steps = ['pending', 'assigned', 'accepted', 'en_route', 'arrived', 'in_progress', 'completed'];

/// The numbered vertical progress of Control Design V2, derived from the status and the audit events. A time appears
/// only where the event exists. A cancelled or declined order has no current step.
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
    final current = o.status == 'confirmed' ? 0 : _steps.indexOf(o.status);
    // A closed order keeps only what its events say happened.
    DateTime? at(int i) {
      if (i == 0) return o.createdAt;
      for (final e in events) {
        if (e.toStatus == _steps[i]) return e.at;
      }
      return null;
    }

    String two(int v) => v.toString().padLeft(2, '0');
    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          IntrinsicHeight(
            key: Key('step-${_steps[i]}'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: i <= current || at(i) != null ? z.primary : z.primaryContainer,
                      child: Text(
                        '${i + 1}',
                        textScaler: TextScaler.noScaling,
                        style: t.bodySmall?.copyWith(
                          color: i <= current || at(i) != null ? Theme.of(context).colorScheme.onPrimary : z.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (i < _steps.length - 1) Expanded(child: Container(width: 2, color: z.outline)),
                  ],
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i == 0 ? s['odCreated'] : orderStatusLabel(s, _steps[i]),
                          style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          switch (at(i)) {
                            final d? => '${two(d.day)}.${two(d.month)}, ${two(d.hour)}:${two(d.minute)}',
                            null when i == current => s['odStepCurrent'],
                            null => current < 0 || i < current ? '—' : s['odStepWaiting'],
                          },
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
