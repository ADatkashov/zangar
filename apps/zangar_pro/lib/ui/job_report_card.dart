import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'job_fact.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'estimate_unit.dart';

class JobReportCard extends StatelessWidget {
  const JobReportCard({super.key, required this.estimates, required this.photos});
  final List<Estimate> estimates;
  final List<JobPhoto> photos;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final approvedTotal = estimates.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
    final approvedEstimate = estimates.where((e) => e.status == EstimateStatus.approved).firstOrNull;
    return ZCard(
      key: const Key('final-report'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['finalReportTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          JobFact(
            icon: Icons.photo_library_outlined,
            value: '${s['photosBefore']}: ${photos.where((p) => p.kind == PhotoKind.before).length}',
          ),
          const SizedBox(height: ZSpace.xs),
          JobFact(
            icon: Icons.photo_library_outlined,
            value: '${s['photosAfter']}: ${photos.where((p) => p.kind == PhotoKind.after).length}',
          ),
          if (approvedEstimate != null && approvedEstimate.lines.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            // Ref 53: completed works checklist from the approved estimate lines.
            if (approvedEstimate.lines.any((l) => l.kind == EstimateLineKind.service)) ...[
              Text(s['doneWorksTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: ZSpace.xs),
              for (final l in approvedEstimate.lines)
                if (l.kind == EstimateLineKind.service)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, size: 18, color: z.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l.title)),
                        Text('${l.qty} ${unitLabel(s, l.unit)}', style: t.bodySmall?.copyWith(color: z.muted)),
                      ],
                    ),
                  ),
            ],
            if (approvedEstimate.lines.any((l) => l.kind == EstimateLineKind.material)) ...[
              const SizedBox(height: ZSpace.xs),
              Text(s['doneMaterialsTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: ZSpace.xs),
              for (final l in approvedEstimate.lines)
                if (l.kind == EstimateLineKind.material)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(l.title)),
                        Text('${l.qty} ${unitLabel(s, l.unit)}', style: t.bodySmall?.copyWith(color: z.muted)),
                        const SizedBox(width: 8),
                        Text(ProKit.money(l.totalTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
            ],
            const SizedBox(height: ZSpace.xs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s['doneTotalLabel'],
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: z.ink),
                    ),
                  ),
                  Text(
                    ProKit.money(approvedTotal),
                    style: TextStyle(fontFamily: zV31FontFamily, fontSize: 20, fontWeight: FontWeight.w800, color: z.primary),
                  ),
                ],
              ),
            ),
          ] else if (approvedTotal > 0) ...[
            const SizedBox(height: ZSpace.xs),
            JobFact(icon: Icons.request_quote_outlined, value: '${s['approvedEstimateTotal']}: ${ProKit.money(approvedTotal)}'),
          ],
          const SizedBox(height: ZSpace.xs),
          Text(s['reportNote'], style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }
}
