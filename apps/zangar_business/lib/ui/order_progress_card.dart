import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'node_stepper.dart';
import 'order_surface.dart';
import 'strings.dart';

/// Ref 24: the five steps of an order in execution, each timed by the server event that reached it.
class OrderProgressCard extends StatelessWidget {
  const OrderProgressCard({super.key, required this.events});
  final List<OrderEvent> events;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String at(String status) {
      for (final e in events) {
        if (e.toStatus == status) return '${e.at.hour.toString().padLeft(2, '0')}:${e.at.minute.toString().padLeft(2, '0')}';
      }
      return '';
    }

    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: OrderSurface(
        key: const Key('order-progress-card'),
        child: NodeStepper(
          labels: [s['stepCreated'], s['stepAccepted'], s['stepAssigned'], s['stepInWork'], s['stepDone']],
          current: 3,
          playCurrent: true,
          times: [at('pending'), at('confirmed'), at('assigned'), at('in_progress'), ''],
        ),
      ),
    );
  }
}
