import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'accept_flow.dart';
import 'specialist_picker.dart';

/// Opens the sheet over the request. Returns the finished flow; [AcceptFlow.accepted] is null when nothing was taken.
Future<AcceptFlow> showAcceptSheet(BuildContext context, OrdersApi api, Order order) async {
  final flow = AcceptFlow(api, order);
  List<Specialist> people;
  try {
    people = await api.specialists();
  } catch (_) {
    people = const []; // accepting without a master stays possible
  }
  if (context.mounted) await pickSpecialist(context, people, order: order, api: api, flow: flow);
  return flow;
}
