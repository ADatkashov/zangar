import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_v31.dart';
import 'specialist_picker.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// The call-through answer (BZ-V3-039). On DEV the provider is a mock that places no call, and the dialog says so.
Future<void> showCallSession(BuildContext context, CallSession session, {Key? key}) {
  final s = Strings.of(context);
  final mock = session.mode == 'mock';
  return showDialog<void>(
    context: context,
    builder: (_) => V31WorkTheme(
      child: Builder(
        builder: (dialogContext) => OrderDialog(
          key: key,
          title: s[mock ? 'callTestTitle' : 'callCustomer'],
          body: s[mock ? 'callTestBody' : 'callConnecting'],
          actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['gotIt']))],
        ),
      ),
    ),
  );
}

/// The picker over the company's current specialists; null when nobody was chosen. Throws when the list fails.
Future<Specialist?> chooseSpecialist(BuildContext context, OrdersApi api, Order order) async {
  final specialists = await api.specialists();
  if (!context.mounted) return null;
  return pickSpecialist(context, specialists, order: order, api: api);
}
