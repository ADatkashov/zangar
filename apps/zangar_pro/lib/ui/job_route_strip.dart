import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'pro_chrome.dart';
import 'strings.dart';

class JobRouteStrip extends StatelessWidget {
  const JobRouteStrip({super.key, required this.job, required this.onDirections, required this.onCall});
  final Job job;
  final VoidCallback onDirections;
  final VoidCallback onCall;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      key: const Key('job-map-strip'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
        ),
      ),
      child: Container(
        height: 116,
        decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(14)),
        child: Stack(
          children: [
            Center(child: Icon(Icons.location_on, color: z.primary, size: 44)),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_outlined, color: z.primary, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      s['openOnMap'],
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
