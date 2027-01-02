import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'kit.dart';
import 'strings.dart';
import 'visit_card.dart' show openVisit;
import 'workspaces.dart';

/// A status as the V3.1 rows word it: an assigned visit waits for the specialist's answer.
String visitRowStatus(BeautyStrings s, String status) => status == 'assigned' ? s['rowAssigned'] : s.status(status);

/// `V3/ListRow` of one visit: «13:30 · service» over [subtitle]; a tap opens the visit.
class VisitRow extends StatelessWidget {
  const VisitRow({super.key, required this.beauty, required this.visit, required this.subtitle});
  final BeautyWorkspace beauty;
  final Appointment visit;
  final String subtitle;

  @override
  Widget build(BuildContext context) => ZV31ListRow(
    icon: visit.status == 'completed'
        ? ZV31Glyph.checkCircle
        : Appointment.closed.contains(visit.status)
        ? ZV31Glyph.close
        : ZV31Glyph.clock,
    title: '${clock(visit.start)} · ${visit.fullTitle}',
    subtitle: subtitle,
    onTap: () => openVisit(context, beauty, visit.id),
  );
}
