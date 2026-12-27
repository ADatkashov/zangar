import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_status_pill.dart';

/// Order number plus status pill of a schedule card.
///
/// Wraps instead of truncating: when the card is too narrow for both, the pill
/// drops to its own line so the status label is always shown in full.
class ScheduleJobTitleRow extends StatelessWidget {
  const ScheduleJobTitleRow({
    super.key,
    required this.title,
    required this.status,
    required this.statusLabel,
  });

  final String title;
  final JobStatus status;
  final String statusLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.xs,
        runSpacing: 4,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width,
            ),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          ProStatusPill(status: status, label: statusLabel, maxLines: null),
        ],
      ),
    );
  }
}
