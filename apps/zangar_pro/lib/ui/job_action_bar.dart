import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

class JobActionBar extends StatelessWidget {
  const JobActionBar({
    super.key,
    required this.job,
    required this.busy,
    required this.message,
    required this.onAction,
    required this.onDecline,
  });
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
            if (message != null)
              Padding(
                padding: EdgeInsets.only(bottom: actions.isEmpty ? 0 : ZSpace.sm),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message!,
                    key: const Key('job-message'),
                    style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            if (actions.isNotEmpty && job.status != JobStatus.assigned)
              LayoutBuilder(
                builder: (context, bounds) {
                  final primary = next == null
                      ? null
                      : FilledButton(
                          key: Key('action-${next.name}'),
                          onPressed: busy ? null : () => onAction(next),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            backgroundColor: const Color(0xFF028156),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                          child: Text(busy ? '…' : s[next.name], textAlign: TextAlign.center),
                        );
                  final decline = canDecline
                      ? OutlinedButton(
                          key: const Key('action-decline'),
                          onPressed: busy ? null : onDecline,
                          child: Text(s['decline'], textAlign: TextAlign.center),
                        )
                      : null;
                  if (primary != null &&
                      decline != null &&
                      bounds.maxWidth >= 280 &&
                      MediaQuery.textScalerOf(context).scale(16) <= 20) {
                    return Row(
                      children: [
                        Expanded(child: decline),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: primary),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ?primary,
                      if (primary != null && decline != null) const SizedBox(height: ZSpace.sm),
                      ?decline,
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
