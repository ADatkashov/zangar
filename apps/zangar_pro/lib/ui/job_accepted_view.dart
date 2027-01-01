import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'client_photos_card.dart';
import 'job_chat.dart';
import 'job_maps.dart';
import 'strings.dart';
import 'today_job_card.dart';
import 'today_widgets.dart';

/// V3.1 «details» of a job from acceptance to the end of the work: the job card, the route (and rescheduling while the
/// server still takes it), what the customer sent, and the problem link. In work (9625:87162) the card also carries the
/// chat, with the stage bar under it and the work rows under the route.
class JobAcceptedView extends StatelessWidget {
  const JobAcceptedView({
    super.key,
    required this.api,
    required this.job,
    required this.busy,
    required this.onClient,
    required this.onCall,
    required this.onDirections,
    required this.onReschedule,
    required this.onProblem,
    this.sharing,
    this.workPhotos,
    this.workRows = const [],
  });
  final JobsApi api;
  final Job job;
  final bool busy;
  final VoidCallback onClient;
  final VoidCallback onCall;
  final VoidCallback onDirections;
  final VoidCallback onReschedule;
  final VoidCallback onProblem;

  /// On the way: the location consent control.
  final Widget? sharing;

  /// On site: the row that opens the specialist's photos.
  final Widget? workPhotos;

  /// In work: the price, photos and stages rows.
  final List<Widget> workRows;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final note = job.note?.trim();
    final soft = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      backgroundColor: z.primaryContainer,
      foregroundColor: z.onPrimaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final working = job.status == JobStatus.inProgress;
    Widget card(BuildContext context, VoidCallback? onChat, int unread) => TodayJobCard(
      job: job,
      details: true,
      onOpen: onClient,
      onCall: busy ? null : onCall,
      onChat: onChat,
      unread: unread,
      onMap: hasDestination(job) ? () => openJobMap(context, job, MapAction.show) : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: const Key('job-customer-card'),
          child: working ? JobChatAction(api: api, job: job, builder: card) : card(context, null, 0),
        ),
        const SizedBox(height: 12),
        if (working) ...[TodayStageBar(status: job.status), const SizedBox(height: 12)],
        _QuickActions(
          children: [
            if (hasDestination(job))
              FilledButton.icon(
                key: const Key('job-directions'),
                onPressed: onDirections,
                style: soft,
                icon: const Icon(Icons.location_on_outlined, size: 20),
                label: Text(s['todayRoute'], textAlign: TextAlign.center),
              ),
            // The server takes a reschedule request only before departure.
            if (job.status == JobStatus.accepted)
              FilledButton.icon(
                key: const Key('job-reschedule-request'),
                onPressed: busy ? null : onReschedule,
                style: soft,
                icon: const Icon(Icons.calendar_today_outlined, size: 20),
                label: Text(s['jobReschedule'], textAlign: TextAlign.center),
              ),
          ],
        ),
        ?sharing,
        if (workPhotos != null) ...[const SizedBox(height: 4), workPhotos!],
        if (workRows.isNotEmpty) ...[const SizedBox(height: 4), ...workRows],
        ClientPhotosCard(key: ValueKey('client-photos-${job.id}'), api: api, jobId: job.id),
        if (!working) JobChatEntry(key: const ValueKey('job-chat-entry'), api: api, job: job),
        if (job.materialsNeeded) ...[
          const SizedBox(height: 12),
          // The contract carries only a flag, not a list.
          _Line(key: const Key('job-materials'), icon: Icons.layers_outlined, text: '${s['materialsTitle']}. ${s['materialsClarify']}'),
        ],
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Line(key: const Key('job-note'), icon: Icons.chat_bubble_outline, text: '«$note»'),
        ],
        const SizedBox(height: 12),
        TextButton.icon(
          key: const Key('job-problem-report'),
          onPressed: busy ? null : onProblem,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.warning_amber_outlined, size: 20),
          label: Text(s['jobProblemShort'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

/// Side by side; with large text one under the other, so no word is broken.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 8), child],
        ],
      );
    }
    return Row(
      children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: child)],
      ],
    );
  }
}

/// One quiet line: an icon and a sentence.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, size: 20, color: z.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: z.ink)),
          ),
        ],
      ),
    );
  }
}
