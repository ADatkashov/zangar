import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Top of the V2 order summary: status, date and time, the service and the number; the cost only once an
/// estimate is approved (the job itself carries no price).
class JobSummaryHead extends StatelessWidget {
  const JobSummaryHead({super.key, required this.job, this.total = 0, this.showNumber = true});
  final Job job;
  final int total;

  /// Off where the screen title already is the order number.
  final bool showNumber;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final muted = TextStyle(fontSize: 13, color: z.muted, height: 1.3);
    final number = showNumber ? job.orderNumber : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZSpace.sm,
          runSpacing: 6,
          children: [
            ProStatusPill(key: const Key('job-status'), status: job.status, label: statusLabel(s, job.status)),
            Text(formatSlotRange(s.lang, job.slot, job.slotEnd), style: muted),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          job.serviceTitle,
          style: TextStyle(
            fontFamily: zV31FontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: z.ink,
            height: 1.25,
          ),
        ),
        if (number != null)
          Text(s['orderNumberTitle'].replaceAll('{n}', number), key: const Key('job-order-number'), style: muted),
        if (total > 0) ...[
          Divider(height: 22, color: z.outline),
          Row(
            children: [
              Expanded(child: Text(s['jobCost'], style: muted)),
              Flexible(
                child: Text(
                  ProKit.money(total),
                  key: const Key('job-approved-total'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: z.ink),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
