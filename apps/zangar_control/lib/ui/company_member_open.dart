import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import 'specialist_open.dart';
import 'strings.dart';

/// Opens the profile of a team member. The team row knows a name and an id; the profile needs the specialist's record.
Future<void> openCompanyMember(BuildContext context, PartnersApi partners, Specialist member, [ControlOrdersApi? orders]) async {
  final strings = Strings.of(context);
  GlobalSpecialist? person;
  try {
    person = (await partners.controlSpecialists()).where((g) => g.id == member.id).firstOrNull;
  } on Object {
    person = null;
  }
  if (!context.mounted) return;
  if (person == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings['dirFailed'])));
    return;
  }
  await openSpecialistProfile(context, partners, orders, person);
}
