import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_estimate_banner.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Dedicated estimate screen (refs 43/44/45): status banner, order link, itemised
/// works and materials, total. Real estimate data only; cancelling is the existing withdraw.
class EstimateDetailScreen extends StatelessWidget {
  const EstimateDetailScreen({
    super.key,
    required this.estimate,
    required this.job,
    this.onWithdraw,
  });
  final Estimate estimate;
  final Job job;
  final Future<void> Function()? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final e = estimate;
    final works = e.lines.where((l) => l.kind == EstimateLineKind.service);
    final mats = e.lines.where((l) => l.kind == EstimateLineKind.material);
    return Scaffold(
      appBar: AppBar(title: Text(s['estimateTitle'])),
      body: ListView(
        key: const Key('estimate-detail'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          JobEstimateBanner(estimate: e),
          const SizedBox(height: ZSpace.sm),
          ZCard(
            child: Row(
              children: [
                Icon(Icons.build_outlined, color: z.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    job.serviceTitle,
                    style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            e.title,
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (e.note != null && e.note!.isNotEmpty)
            Text(e.note!, style: t.bodyMedium?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          Text(
            s['estComposition'],
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.xs),
          if (works.isNotEmpty)
            _Group(
              s['estWorks'],
              Icons.build_outlined,
              works.toList(),
              s['estSubtotalWorks'],
            ),
          if (mats.isNotEmpty)
            _Group(
              s['estMaterials'],
              Icons.inventory_2_outlined,
              mats.toList(),
              s['estSubtotalMaterials'],
            ),
          ZCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s['estTotalSum'],
                    style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  ProKit.money(e.amountTenge),
                  key: const Key('estimate-detail-total'),
                  style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          if (e.status == EstimateStatus.proposed && onWithdraw != null) ...[
            const SizedBox(height: ZSpace.md),
            OutlinedButton(
              key: const Key('estimate-detail-cancel'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              onPressed: () async {
                final nav = Navigator.of(context);
                await onWithdraw!();
                nav.pop();
              },
              child: Text(s['estCancel']),
            ),
          ],
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.icon, this.lines, this.subtotalLabel);
  final String title;
  final IconData icon;
  final List<EstimateLine> lines;
  final String subtotalLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final subtotal = lines.fold<int>(0, (a, l) => a + l.totalTenge);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: z.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.title, style: t.bodyMedium),
                          Text(
                            '${l.qty} ${l.unit} × ${ProKit.money(l.unitPriceTenge)}',
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ProKit.money(l.totalTenge),
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    subtotalLabel,
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  ProKit.money(subtotal),
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
