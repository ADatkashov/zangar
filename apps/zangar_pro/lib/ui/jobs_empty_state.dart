import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/job_filter.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Empty orders list (refs 81/82/83). The action is real: reset the filter, refresh, or - on the
/// empty Active segment, as the ref's primary button does - jump to the New segment.
class JobsEmptyState extends StatelessWidget {
  const JobsEmptyState({super.key, required this.segment, required this.filterActive, required this.onReset, required this.onRefresh, required this.onGoToNew});
  final JobSegment segment;
  final bool filterActive;
  final VoidCallback onReset;
  final VoidCallback onRefresh;
  final VoidCallback onGoToNew;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final (title, body) = filterActive
        ? (s['jobsEmptyTitle'], s['jobsEmptyBody'])
        : switch (segment) {
            JobSegment.all => (s['jobsEmptyTitle'], s['jobsEmptyBody']),
            JobSegment.fresh => (s['noAssignedTitle'], s['noAssignedBody']),
            JobSegment.active => (s['activeEmptyTitle'], s['activeEmptyBody']),
            JobSegment.history => (s['historyEmptyTitle'], s['historyEmptyBody']),
          };
    final toNew = !filterActive && segment == JobSegment.active;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return ProCenteredState(
      key: const Key('jobs-empty'),
      titleSize: 22,
      illustration: ProOrdersStateIllustration(
        segment == JobSegment.active ? ProOrdersArt.active : segment == JobSegment.history ? ProOrdersArt.history : ProOrdersArt.assigned,
      ),
      title: title,
      message: body,
      child: toNew
          ? FilledButton.icon(
              key: const Key('jobs-empty-action'),
              onPressed: onGoToNew,
              icon: const Icon(Icons.explore_outlined, size: 20),
              label: Text(s['goToNewJobs']),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: shape),
            )
          : Align(
              child: FilledButton.icon(
                key: const Key('jobs-empty-action'),
                onPressed: filterActive ? onReset : onRefresh,
                icon: const Icon(Icons.refresh, size: 20),
                label: Text(filterActive ? s['reset'] : s['refresh']),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(210, 46),
                  backgroundColor: ProPalette.tile(Theme.of(context).brightness == Brightness.dark),
                  foregroundColor: z.primary,
                  shape: shape,
                ),
              ),
            ),
    );
  }
}
