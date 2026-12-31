import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_photo_row.dart';
import 'strings.dart';

/// Refs 46/52: photo evidence opens per-kind dedicated screens (capturing and
/// uploading there); this card shows the counts and thumbnails like ref 33.
class JobPhotosCard extends StatelessWidget {
  const JobPhotosCard({super.key, required this.photos, required this.onOpen, required this.thumbnail});
  final List<JobPhoto> photos;
  final ValueChanged<PhotoKind> onOpen;
  final Future<String?> Function(String) thumbnail;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('job-photos-entry'),
      child: Column(
        children: [
          for (var i = 0; i < PhotoKind.values.length; i++) ...[
            if (i > 0) Divider(color: z.outline.withValues(alpha: 0.5)),
            JobPhotoRow(photos: photos, kind: PhotoKind.values[i], onOpen: onOpen, thumbnail: thumbnail),
          ],
        ],
      ),
    );
  }
}

/// Reschedule (before departure) and problem report entries under the job.
class JobSecondaryActions extends StatelessWidget {
  const JobSecondaryActions({super.key, required this.status, required this.busy, required this.onReschedule, required this.onProblem});
  final JobStatus status;
  final bool busy;
  final VoidCallback onReschedule;
  final VoidCallback onProblem;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Before the answer the screen is quiet (V3.1): the two entries stay, as plain text.
    if (status == JobStatus.assigned) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: ZSpace.sm,
        children: [
          TextButton(
            key: const Key('job-reschedule-request'),
            onPressed: busy ? null : onReschedule,
            child: Text(s['jobReschedule']),
          ),
          TextButton(
            key: const Key('job-problem-report'),
            onPressed: busy ? null : onProblem,
            child: Text(s['jobProblemShort']),
          ),
        ],
      );
    }
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status == JobStatus.assigned || status == JobStatus.accepted) ...[
            OutlinedButton.icon(
              key: const Key('job-reschedule-request'),
              onPressed: busy ? null : onReschedule,
              icon: const Icon(Icons.date_range_outlined),
              label: Text(s['requestReschedule']),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          OutlinedButton.icon(
            key: const Key('job-problem-report'),
            onPressed: busy ? null : onProblem,
            icon: const Icon(Icons.warning_amber_outlined),
            label: Text(s['reportProblem']),
          ),
        ],
      ),
    );
  }
}
