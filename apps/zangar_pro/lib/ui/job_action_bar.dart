import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_cancellation_card.dart';
import 'strings.dart';
import 'pro_palette.dart';
import 'slide_action.dart';

/// What sits at the foot of the job screen; nothing when there is nothing to do or say.
Widget? jobBottomBar({
  required Job job,
  required bool busy,
  required String? message,
  required ValueChanged<JobAction> onAction,
  required VoidCallback onDecline,
  required ValueChanged<JobAction> onSlide,
}) {
  if (job.status == JobStatus.cancelled) return const JobBackToOrdersButton();
  if (job.nextActions.isEmpty && message == null) return null;
  return JobActionBar(
    job: job,
    busy: busy,
    message: message,
    onAction: onAction,
    onDecline: onDecline,
    onSlide: onSlide,
  );
}

/// Two or three stacked actions are tall: with large text or a short screen they scroll with the content.
bool jobBarScrolls(BuildContext context, Job job) =>
    (job.status == JobStatus.assigned || job.status == JobStatus.accepted) && footScrolls(context);

bool footScrolls(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13 || MediaQuery.sizeOf(context).height < 560;

class JobActionBar extends StatelessWidget {
  const JobActionBar({
    super.key,
    required this.job,
    required this.busy,
    required this.message,
    required this.onAction,
    required this.onDecline,
    required this.onSlide,
  });
  final ValueChanged<JobAction> onSlide;
  final Job job;
  final bool busy;
  final String? message;
  final ValueChanged<JobAction> onAction;
  final VoidCallback onDecline;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final actions = job.nextActions;
    final next = actions.where((action) => action != JobAction.decline).firstOrNull;
    final canDecline = actions.contains(JobAction.decline);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message != null) _message(context, actions.isEmpty),
            if (job.status == JobStatus.assigned)
              AssignedActions(busy: busy, onAccept: () => onSlide(JobAction.accept), onDecline: onDecline)
            else if (job.status == JobStatus.accepted && next != null) ...[
              SlideAction(
                key: ValueKey('job-slide-${job.id}-${next.name}'),
                label: s[next.name],
                tapLabel: s['todaySlideAlternative'],
                cancelLabel: s['close'],
                onConfirmed: busy ? null : () => onSlide(next),
              ),
              if (canDecline)
                TextButton(
                  key: const Key('action-decline'),
                  onPressed: busy ? null : onDecline,
                  style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: Text(s['jobDeclineOrder'], textAlign: TextAlign.center),
                ),
            ] else if (actions.isNotEmpty) ...[
              if (next != null) _primary(context, next, s),
              if (next != null && canDecline) const SizedBox(height: ZSpace.xs),
              if (canDecline)
                TextButton(
                  key: const Key('action-decline'),
                  onPressed: busy ? null : onDecline,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: z.ink,
                    textStyle: t.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  child: Text(s['decline'], textAlign: TextAlign.center),
                ),
            ],
          ],
        ),
      ),
    );
  }

  static const _labels = {
    JobAction.depart: 'departStart',
    JobAction.start: 'startConfirmButton',
    JobAction.complete: 'completeWorkAction',
  };

  Widget _message(BuildContext context, bool alone) => Padding(
    padding: EdgeInsets.only(bottom: alone ? 0 : ZSpace.sm),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message!,
        key: const Key('job-message'),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w600),
      ),
    ),
  );

  /// One dominant full-width CTA (ref 24); starting the trip carries the navigation icon.
  Widget _primary(BuildContext context, JobAction next, Strings s) {
    final depart = next == JobAction.depart;
    return FilledButton(
      key: Key('action-${next.name}'),
      onPressed: busy ? null : () => onAction(next),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: ProPalette.action,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(depart ? 18 : 26)),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!busy && (depart || next == JobAction.complete)) ...[
            Icon(depart ? Icons.near_me_outlined : Icons.check_circle_outline, size: 24),
            const SizedBox(width: 10),
          ],
          Flexible(child: Text(busy ? '…' : s[_labels[next] ?? next.name], textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// Accept and decline under a fresh assignment. Accept is sent at once, as on «Today».
class AssignedActions extends StatelessWidget {
  const AssignedActions({super.key, required this.busy, required this.onAccept, required this.onDecline});
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const Key('action-accept'),
          onPressed: busy ? null : onAccept,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: ProPalette.action,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(busy ? '…' : s['accept'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: ZSpace.xs),
        TextButton(
          key: const Key('action-decline'),
          onPressed: busy ? null : onDecline,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: Text(s['decline'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
