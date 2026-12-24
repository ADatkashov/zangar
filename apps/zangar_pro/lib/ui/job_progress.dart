import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'job_card.dart' show hhmm;
import 'strings.dart';

/// Horizontal five-step progress of refs 29/33 (Принят → В пути → На месте → В работе → Завершён).
class JobProgress extends StatelessWidget {
  const JobProgress({
    super.key,
    required this.status,
    required this.strings,
    this.stepTimes = const {},
    this.flat = false,
  });

  /// Inside another card (ref 33): no surface of its own.
  final bool flat;

  final JobStatus status;
  final Strings strings;

  /// When each step happened (refs 29/31/33 show the time under completed
  /// steps); empty on older servers without the timestamps.
  final Map<JobStatus, DateTime> stepTimes;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final steps = JobStatus.values
        .where((s) => s != JobStatus.cancelled)
        .skip(1)
        .toList();
    final icons = {
      JobStatus.accepted: Icons.check,
      JobStatus.enRoute: Icons.directions_car_filled,
      JobStatus.arrived: Icons.location_on,
      JobStatus.inProgress: Icons.build,
      JobStatus.completed: Icons.check,
    };
    return Container(
      key: const Key('job-progress'),
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      decoration: flat ? null : BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Semantics(
                key: Key('job-step-${steps[i].name}'),
                selected: steps[i] == status,
                child: Column(
                  children: [
                    SizedBox(
                      height: 30,
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == 0
                                  ? Colors.transparent
                                  : (steps[i].index <= status.index
                                        ? z.primary
                                        : z.outline),
                            ),
                          ),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: steps[i].index <= status.index
                                  ? z.primary
                                  : z.card,
                              border: Border.all(
                                color: steps[i].index <= status.index
                                    ? z.primary
                                    : z.outline,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              steps[i].index < status.index
                                  ? Icons.check
                                  : icons[steps[i]],
                              size: 16,
                              color: steps[i].index <= status.index
                                  ? Colors.white
                                  : z.muted,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == steps.length - 1
                                  ? Colors.transparent
                                  : (steps[i].index < status.index
                                        ? z.primary
                                        : z.outline),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusLabel(strings, steps[i]),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        color: steps[i].index > status.index
                            ? z.muted
                            : z.primary,
                        fontWeight: steps[i] == status
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                    if (stepTimes[steps[i]] != null && steps[i].index <= status.index)
                      Text(
                        steps[i] == JobStatus.inProgress
                            ? '${strings['stepFrom']} ${hhmm(stepTimes[steps[i]]!)}'
                            : hhmm(stepTimes[steps[i]]!),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: z.muted,
                          height: 1.2,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
