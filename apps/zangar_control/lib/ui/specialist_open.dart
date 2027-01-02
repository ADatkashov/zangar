import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../shell/control_backends.dart';
import 'specialist_history.dart';
import 'specialist_profile.dart';

/// Opens the profile of [person] above the current page; its order history opens there too.
Future<void> openSpecialistProfile(
  BuildContext context,
  PartnersApi partners,
  ControlOrdersApi? orders,
  GlobalSpecialist person,
) async {
  final history = await Navigator.of(context).push<SpecialistProfileExit>(
    MaterialPageRoute<SpecialistProfileExit>(
      settings: RouteSettings(name: 'dest:specialist:${person.id}'),
      builder: (_) => SpecialistProfileScreen(
        api: partners,
        orders: orders,
        profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
        servicesApi: ControlBackends.maybeOf(context)?.specialistRequests,
        initial: person,
      ),
    ),
  );
  if (!context.mounted || history == null) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (route) => Scaffold(
        appBar: AppBar(title: Text(history.name)),
        body: SpecialistHistory(specialist: history, api: orders!, onBack: () => Navigator.of(route).pop()),
      ),
    ),
  );
}
