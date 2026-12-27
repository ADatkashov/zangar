import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_status.dart';
import 'strings.dart';

/// The chat header of a job: only what the job returned.
ChatHeader jobChatHeader(Strings s, Job job) => ChatHeader(
  name: job.customerName ?? '',
  orderNumber: job.orderNumber ?? '',
  status: statusLabel(s, job.status),
);

Future<ChatHeader?> Function(BuildContext) jobChatHeaderLoader(JobsApi api, String jobId) => (context) async {
  final s = Strings.of(context);
  final job = (await api.list()).where((j) => j.id == jobId).firstOrNull;
  return job == null ? null : jobChatHeader(s, job);
};

/// The entry of the job screen; reachable after the job ends while there is something to read.
class JobChatEntry extends StatelessWidget {
  const JobChatEntry({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  Widget build(BuildContext context) => ChatEntry(
    bookingId: job.id,
    header: jobChatHeader(Strings.of(context), job),
    loadHeader: jobChatHeaderLoader(api, job.id),
    padding: const EdgeInsets.only(top: ZSpace.sm),
  );
}
