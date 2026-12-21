import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

class JobCancellationCard extends StatelessWidget {
  const JobCancellationCard({super.key, required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: ZCard(
        key: const Key('job-cancelled-banner'),
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, color: z.danger),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['cancelledTitle'], style: t.titleSmall?.copyWith(color: z.danger)),
                  Text(s['cancelledBody'], style: t.bodyMedium),
                  if (job.cancelReasonCategory != null)
                    Text(
                      '${s['cancelCategoryTitle']}: ${s['cancelCategory_${job.cancelReasonCategory}']}',
                      key: const Key('job-cancel-category'),
                      style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
