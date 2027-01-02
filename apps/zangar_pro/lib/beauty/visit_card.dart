import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'appointment_screen.dart';
import 'strings.dart';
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

/// The V3.1 status tag of a visit (`127:204180` and the following frames).
ZV31StatusTag visitTag(BeautyStrings s, String status) => switch (status) {
  'assigned' => ZV31StatusTag(s['awaiting'], tone: ZV31Tone.warning),
  'accepted' => ZV31StatusTag(s.status(status), tone: ZV31Tone.info),
  'in_progress' => ZV31StatusTag(s['visitRunning'], tone: ZV31Tone.info),
  'completed' => ZV31StatusTag(s.status(status), tone: ZV31Tone.success),
  'cancelled' || 'declined' || 'no_show' => ZV31StatusTag(s.status(status), tone: ZV31Tone.danger),
  _ => ZV31StatusTag(s.status(status)),
};
