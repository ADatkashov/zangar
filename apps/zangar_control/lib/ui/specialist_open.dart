import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../shell/control_backends.dart';
import 'specialist_profile.dart';

/// Opens the profile of [person] above the current page, on its [tab].
Future<void> openSpecialistProfile(
  BuildContext context,
  PartnersApi partners,
  ControlOrdersApi? orders,
  GlobalSpecialist person, {
  SpecialistTab tab = SpecialistTab.profile,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    settings: RouteSettings(name: 'dest:specialist:${person.id}'),
    builder: (_) => SpecialistProfileScreen(
      api: partners,
      orders: orders,
      profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
      servicesApi: ControlBackends.maybeOf(context)?.specialistRequests,
      initial: person,
      tab: tab,
    ),
  ),
);
