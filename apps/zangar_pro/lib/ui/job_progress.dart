import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart' show hhmm;
import 'job_status.dart' show statusLabel;
import 'strings.dart';
import 'v2.dart';

/// «Ход работы» of Design V2: the six server statuses as a vertical stepper, with the time of each step
/// where the server recorded one.
class JobProgress extends StatelessWidget {
  const JobProgress({super.key, required this.status, required this.strings, this.stepTimes = const {}});

  JobProgress.of(Job job, Strings strings, {Key? key})
    : this(
        key: key,
        status: job.status,
        strings: strings,
        stepTimes: {
          JobStatus.accepted: ?job.acceptedAt,
          JobStatus.enRoute: ?job.enRouteAt,
          JobStatus.arrived: ?job.arrivedAt,
          JobStatus.inProgress: ?job.startedAt,
        },
      );

  final JobStatus status;
  final Strings strings;

  /// Empty on older servers without the timestamps.
  final Map<JobStatus, DateTime> stepTimes;

  @override
  Widget build(BuildContext context) {
    final steps = [
      for (final s in JobStatus.values)
        if (s != JobStatus.cancelled) s,
    ];
    return Column(
      key: const Key('job-progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V2Section(strings['jobProgressTitle']),
        V2Card(
          child: Column(children: [for (final step in steps) _step(context, step, last: step == steps.last)]),
        ),
      ],
    );
  }

  Widget _step(BuildContext context, JobStatus step, {required bool last}) {
    final z = ZangarColors.of(context);
    final current = step == status;
    final done = step.index < status.index || (current && status == JobStatus.completed);
    final time = step.index <= status.index ? stepTimes[step] : null;
    final state = strings[done ? 'stepDone' : (current ? 'stepCurrent' : 'stepExpected')];
    final title = statusLabel(strings, step);
    final note = time == null ? state : '$state · ${hhmm(time)}';
    final success = z.success;
    return Semantics(
      key: Key('job-step-${step.name}'),
      container: true,
      selected: current,
      label: title,
      value: note,
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? success.bg : (current ? z.primary : z.primaryContainer),
                  ),
                  child: done
                      ? Icon(Icons.check, size: 15, color: success.fg)
                      : Text(
                          '${step.index + 1}',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: current ? z.onPrimary : z.muted,
                          ),
                        ),
                ),
                if (!last) Expanded(child: Container(width: 2, color: z.outline)),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: z.ink),
                    ),
                    Text(note, style: TextStyle(fontSize: 12, color: z.muted)),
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
