import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_plain_fact.dart';
import 'job_status.dart' show statusLabel;
import 'pro_palette.dart';
import 'strings.dart';

/// A cancelled order (Figma V3.1 `127:202736`): what it was, why it stopped, when and where it would have been.
class JobCancelledView extends StatelessWidget {
  const JobCancelledView({super.key, required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final category = job.cancelReasonCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: JobChip(key: const Key('job-status'), label: statusLabel(s, job.status), icon: Icons.schedule, quiet: true),
        ),
        const SizedBox(height: 12),
        Text(
          job.serviceTitle,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink, height: 1.2),
        ),
        const SizedBox(height: 16),
        Container(
          key: const Key('job-cancelled-banner'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: z.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: z.danger, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['cancelledTitle'], style: TextStyle(fontWeight: FontWeight.w800, color: z.danger)),
                    // Only the structured category: the customer's own words never reach Pro.
                    if (category != null)
                      Text(
                        '${s['cancelCategoryTitle']}: ${s['cancelCategory_$category']}',
                        key: const Key('job-cancel-category'),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: z.danger),
                      ),
                    Text(s['cancelledBody'], style: TextStyle(fontSize: 13, color: z.danger)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        JobFact(icon: Icons.calendar_today_outlined, title: jobWhen(s, job.slot)),
        const SizedBox(height: 12),
        JobFact(
          icon: Icons.location_on_outlined,
          title: job.address,
          titleKey: const Key('job-address'),
          subtitle: job.customerName,
          subtitleKey: const Key('job-customer'),
        ),
      ],
    );
  }
}

/// Ref 25: the single exit of a cancelled order.
class JobBackToOrdersButton extends StatelessWidget {
  const JobBackToOrdersButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          key: const Key('job-back-to-orders'),
          onPressed: () => Navigator.of(context).maybePop(),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: ProPalette.action,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(Strings.of(context)['backToOrders'], textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
