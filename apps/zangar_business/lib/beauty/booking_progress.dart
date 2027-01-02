import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';

/// Where a standing visit is: the steps before the service (V3-151), a bar while it runs (V3-152). The server sends no
/// time of a step, so the steps show none.
class BookingProgress extends StatelessWidget {
  const BookingProgress(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    // The bar counts the lifecycle after the request: confirmed, assigned, accepted, in progress, completed.
    if (status == 'in_progress') return ZV31StageBar(stage: 4, caption: s['s_in_progress']);
    final current = status == 'confirmed' ? 0 : 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      ZV31SectionHeader(title: s['progress']),
      for (final (i, title) in [s['s_confirmed'], s['stepAssigned'], s['stepService']].indexed)
        ZV31TimelineItem(
          title: title,
          state: i < current ? ZV31StepState.done : (i == current ? ZV31StepState.current : ZV31StepState.next),
          stateLabel: s[i < current ? 'stepDone' : (i == current ? 'stepNow' : 'stepWait')],
        ),
    ]);
  }
}
