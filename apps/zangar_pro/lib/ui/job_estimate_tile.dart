import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'estimate_unit.dart';
import 'job_estimate_banner.dart';

class JobEstimateTile extends StatelessWidget {
  const JobEstimateTile({super.key, required this.estimate, required this.onWithdraw, this.onOpen});
  final Estimate estimate;
  final VoidCallback? onWithdraw;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final e = estimate;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('estimate-${e.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            JobEstimateBanner(estimate: e),
            if (e.status != EstimateStatus.withdrawn) const SizedBox(height: ZSpace.sm),
            Text(
              '${e.kind == EstimateKind.extra ? s['kindExtra'] : s['kindEstimate']}: ${e.title}',
              style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(ProKit.money(e.amountTenge), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (e.lines.isNotEmpty)
                  Flexible(child: Text(s['estItemsCount'].replaceAll('{n}', '${e.lines.length}'), style: t.bodyMedium?.copyWith(color: z.muted))),
              ],
            ),
            if (e.note != null && e.note!.isNotEmpty) Text(e.note!, style: t.bodyMedium?.copyWith(color: z.muted)),
            for (final l in e.lines)
              Text(
                '${l.title} — ${l.qty} ${unitLabel(s, l.unit)} × ${ProKit.money(l.unitPriceTenge)} = ${ProKit.money(l.totalTenge)}',
                key: Key('estimate-line-${e.id}-${l.id ?? l.title}'),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            const SizedBox(height: ZSpace.sm),
            ZStatusBadge(
              kind: switch (e.status) {
                EstimateStatus.proposed => ZStatusKind.pending,
                EstimateStatus.approved => ZStatusKind.success,
                EstimateStatus.rejected => ZStatusKind.declined,
                EstimateStatus.withdrawn => ZStatusKind.neutral,
              },
              label: s['pS${e.status.name}'],
            ),
            if (onOpen != null)
              TextButton(key: Key('estimate-open-${e.id}'), onPressed: onOpen, child: Text(s['estOpen'])),
            if (e.status == EstimateStatus.proposed)
              TextButton(key: Key('withdraw-${e.id}'), onPressed: onWithdraw, child: Text(s['withdraw'])),
          ],
        ),
      ),
    );
  }
}
