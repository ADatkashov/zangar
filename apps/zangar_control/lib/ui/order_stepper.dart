import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Statuses a visit goes through; `pending` and `confirmed` are both the new order.
const _steps = ['pending', 'assigned', 'accepted', 'en_route', 'arrived', 'in_progress', 'completed'];

/// The vertical progress of an order (Figma 127:248460), derived from the status and the audit events. A time appears
/// only where the event exists. A cancelled or declined order has no current step.
class OrderStepper extends StatelessWidget {
  const OrderStepper({super.key, required this.order, required this.events, this.nearOnly = false});

  /// Only the previous, the current and the next step (the phone overview).
  final bool nearOnly;

  final ControlOrder order;
  final List<AuditEvent> events;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final current = o.status == 'confirmed' ? 0 : _steps.indexOf(o.status);
    // A closed order keeps only what its events say happened.
    DateTime? at(int i) {
      if (i == 0) return o.createdAt;
      for (final e in events) {
        if (e.toStatus == _steps[i]) return e.at;
      }
      return null;
    }

    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          if (!nearOnly || current < 0 || (i - current).abs() <= 1)
          OrderHistoryLine31(
            key: Key('step-${_steps[i]}'),
            done: i < current || at(i) != null || (i == current && o.status == 'completed'),
            current: i == current && o.status != 'completed',
            title: i == 0 ? s['odCreated'] : orderStatusLabel(s, _steps[i]),
            time: switch (at(i)) {
              final d? => orderWhen31(d),
              null when i == current => s['odStepCurrent'],
              null => current < 0 || i < current ? '—' : null,
            },
          ),
      ],
    );
  }
}
