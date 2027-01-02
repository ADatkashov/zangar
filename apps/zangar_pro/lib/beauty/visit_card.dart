import 'package:material_ui/material_ui.dart';

import 'appointment_screen.dart';
import 'workspaces.dart';

/// Opens a visit and re-reads the Beauty screens when the user comes back.
Future<void> openVisit(BuildContext context, BeautyWorkspace beauty, String id) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BeautyAppointmentScreen(beauty: beauty, id: id),
    ),
  );
  beauty.changes.bump();
}
