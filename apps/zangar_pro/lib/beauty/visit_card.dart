import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDay;
import 'appointment_screen.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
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

/// The V2 order card: tile, number and status, service, client and time, price.
class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.beauty, required this.visit});
  final BeautyWorkspace beauty;
  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final small = TextStyle(fontSize: 12, color: z.muted);
    final client = beauty.api.clientOf(visit.id)?.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: BeautyCard(
        key: Key('visit-${visit.id}'),
        onTap: () => openVisit(context, beauty, visit.id),
        child: Row(
          children: [
            const BeautyIconTile(Icons.content_cut),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('#${visit.number}', style: small)),
                      BeautyChip(s.status(visit.status), visitColors(context, visit.status)),
                    ],
                  ),
                  Text(
                    visit.fullTitle,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                  Text([?client, clock(visit.start), formatDay(s.lang, visit.start)].join(' · '), style: small),
                  const SizedBox(height: 8),
                  Text(
                    price(s, visit.priceFrom, visit.price),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: z.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
