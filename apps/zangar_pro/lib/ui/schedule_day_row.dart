import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart' show hhmm;
import 'job_status.dart' show statusLabel;
import 'strings.dart';

/// The tile icon of an order: done, cancelled, or still ahead.
ZV31Glyph scheduleGlyph(JobStatus status) => switch (status) {
  JobStatus.completed => ZV31Glyph.checkCircle,
  JobStatus.cancelled => ZV31Glyph.close,
  _ => ZV31Glyph.clock,
};

/// V3.1 ListRow of the day and month views: «11:00 · service», «status · address».
class ScheduleDayRow extends StatelessWidget {
  const ScheduleDayRow({super.key, required this.job, required this.onTap});
  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ZV31ListRow(
        icon: scheduleGlyph(job.status),
        title: '${hhmm(job.slot)} · ${job.serviceTitle}',
        subtitle: '${statusLabel(s, job.status)} · ${job.address}',
        onTap: onTap,
      ),
    );
  }
}
