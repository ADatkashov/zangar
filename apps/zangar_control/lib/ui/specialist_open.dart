import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import '../shell/control_backends.dart';
import 'performance_screen.dart';
import 'specialist_history.dart';
import 'specialist_profile.dart';

/// Opens the profile of [person] above the current page; its «rating» and «history» exits open there too.
Future<void> openSpecialistProfile(
  BuildContext context,
  PartnersApi partners,
  ControlOrdersApi? orders,
  GlobalSpecialist person,
) async {
  final exit = await Navigator.of(context).push<SpecialistProfileExit>(
    MaterialPageRoute<SpecialistProfileExit>(
      settings: RouteSettings(name: 'dest:specialist:${person.id}'),
      builder: (_) => SpecialistProfileScreen(
        api: partners,
        orders: orders,
        profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
        initial: person,
      ),
    ),
  );
  if (!context.mounted || exit == null) return;
  final who = exit.person;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (route) {
        void back() => Navigator.of(route).pop();
        return Scaffold(
          appBar: AppBar(title: Text(who.name)),
          body: exit.rating
              ? PerformanceScreen(
                  api: partners as PerformanceApi,
                  id: who.id,
                  specialist: true,
                  name: who.name,
                  subtitle: who.partnerName,
                  onBack: back,
                  onProfile: back,
                )
              : SpecialistHistory(specialist: who, api: orders!, onBack: back),
        );
      },
    ),
  );
}
