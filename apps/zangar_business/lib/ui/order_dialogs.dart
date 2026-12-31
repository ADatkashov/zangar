import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'specialist_picker.dart';
import 'strings.dart';

/// The call-through answer. On DEV the provider is a mock that places no call, and the dialog says so.
Future<void> showCallSession(BuildContext context, CallSession session, {Key? key}) {
  final s = Strings.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: key,
      title: Text(session.customerName ?? s['customer']),
      content: Text('${s['callCustomer']}: ${session.mode} — ${s['callMockNote']}'),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
    ),
  );
}

/// The picker over the company's current specialists; null when nobody was chosen. Throws when the list fails.
Future<Specialist?> chooseSpecialist(BuildContext context, OrdersApi api, Order order) async {
  final specialists = await api.specialists();
  if (!context.mounted) return null;
  return pickSpecialist(context, specialists, assignedId: order.specialistId, api: api, slot: order.slot, order: order);
}
