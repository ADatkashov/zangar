import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../location/location_sharing.dart';
import 'location_sharing_scope.dart';
import 'strings.dart';

/// The consent control of one order on the way: off until the specialist switches it on, and it always says
/// whether points are going out. Absent where the app has no sharing (tests, captures) or off the trip.
class LocationSharingCard extends StatelessWidget {
  const LocationSharingCard({super.key, required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final sharing = LocationSharingScope.of(context);
    if (sharing == null || job.status != JobStatus.enRoute) return const SizedBox.shrink();
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final on = sharing.jobId == job.id;
    final sentAt = sharing.sentAt;
    // Another order's state is not this card's business.
    final issue = on || sharing.jobId == null ? sharing.issue : null;
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: ZCard(
        key: const Key('location-sharing'),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(on ? Icons.my_location : Icons.location_disabled, color: z.primary, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(s[on ? 'shareOn' : 'shareTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            Text(s[on ? 'shareSeenBy' : 'shareConsent'], style: t.bodyMedium?.copyWith(color: z.muted)),
            if (on && issue == null) ...[
              const SizedBox(height: 4),
              Text(
                sentAt == null ? s['shareLocating'] : s['shareSentAt'].replaceAll('{time}', _hhmm(CityTime.fromInstant(sentAt))),
                key: const Key('location-sharing-status'),
                style: t.bodyMedium?.copyWith(color: z.ink),
              ),
            ],
            if (issue != null) ...[
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  s['shareIssue_${issue.name}'],
                  key: const Key('location-sharing-issue'),
                  style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: ZSpace.sm),
            _button(context, sharing, s, on),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context, LocationSharing sharing, Strings s, bool on) {
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: ZangarColors.of(context).primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    return on
        ? OutlinedButton(key: const Key('location-sharing-stop'), style: style, onPressed: sharing.stop, child: Text(s['shareStop']))
        : OutlinedButton.icon(
            key: const Key('location-sharing-start'),
            style: style,
            onPressed: () => sharing.start(job),
            icon: const Icon(Icons.share_location, size: 20),
            label: Text(s['shareStart'], textAlign: TextAlign.center),
          );
  }

  static String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
