import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';

/// Soft banner above the job card (refs 21/29/31/33): what the job is waiting for right now.
/// Elapsed working time for the ref-33 chip: «00:12:34» from startedAt, or the
/// honest placeholder on older servers that do not send the field.
String _elapsedLabel(DateTime? startedAt) {
  if (startedAt == null) return '--:--:--';
  var d = CityTime.now().difference(startedAt);
  if (d.isNegative) d = Duration.zero;
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(d.inHours)}:${p(d.inMinutes % 60)}:${p(d.inSeconds % 60)}';
}

class JobStatusBanner extends StatelessWidget {
  const JobStatusBanner({
    super.key,
    required this.status,
    required this.s,
    this.startedAt,
  });
  final JobStatus status;
  final Strings s;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, String title, String body) = switch (status) {
      JobStatus.assigned => (
        Icons.event_available_outlined,
        s['bnAssignedT'],
        s['bnAssignedB'],
      ),
      JobStatus.enRoute => (
        Icons.directions_car_filled,
        statusLabel(s, status),
        s['bnEnRouteB'],
      ),
      JobStatus.arrived => (
        Icons.location_on,
        statusLabel(s, status),
        s['bnArrivedB'],
      ),
      _ => (Icons.play_arrow_rounded, s['bnWorkT'], s['bnWorkB']),
    };
    final tint = dark ? ProPalette.tileDark : ProPalette.tileSelected;
    final hero = status == JobStatus.arrived;
    final working = status == JobStatus.inProgress;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 340;
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Container(
            key: const Key('job-banner'),
            clipBehavior: Clip.antiAlias,
            padding: EdgeInsets.all(hero ? 14 : (working ? 8 : 12)),
            decoration: BoxDecoration(
              color: hero ? null : tint,
              gradient: hero
                  ? LinearGradient(colors: [tint, tint.withValues(alpha: 0.35)])
                  : null,
              borderRadius: BorderRadius.circular(hero ? 24 : 16),
            ),
            child: Stack(
              children: [
                if (hero && wide)
                  const Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 120,
                    child: ProHouseIllustration(),
                  ),
                Row(
                  children: [
                    Container(
                      width: hero ? 64 : (working ? 38 : 46),
                      height: hero ? 64 : (working ? 38 : 46),
                      decoration: BoxDecoration(
                        color: z.primary,
                        shape: (status == JobStatus.assigned || working)
                            ? BoxShape.rectangle
                            : BoxShape.circle,
                        borderRadius: (status == JobStatus.assigned || working)
                            ? BorderRadius.circular(12)
                            : null,
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: hero ? 36 : 26,
                      ),
                    ),
                    SizedBox(width: hero ? 16 : 12),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: hero && wide ? 100 : 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // En route the banner title is the screen's only status label (ref 29).
                            Text(
                              title,
                              key: status == JobStatus.enRoute ? const Key('job-status-title') : null,
                              style: TextStyle(fontFamily: zV31FontFamily, fontSize: hero ? 26 : (working ? 15 : 18), fontWeight: FontWeight.w800, color: z.ink, height: 1.2),
                            ),
                            Text(
                              body,
                              style: TextStyle(
                                fontSize: hero ? 15 : (working ? 12.5 : 14),
                                color: z.ink.withValues(alpha: 0.75),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (working && wide)
                      // The elapsed-time chip of ref 33: live from startedAt (API 1.70.0),
                      // recomputed on rebuild (no periodic ticker - pumpAndSettle safety);
                      // the honest placeholder remains on older servers without the field.
                      Container(
                        key: const Key('job-timer'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: dark
                              ? ProPalette.tileDark
                              : const Color(0xFFE6E2F7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: 20,
                              color: z.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _elapsedLabel(startedAt),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: z.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
