import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_estimate_banner.dart';
import 'pro_chrome.dart';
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
      appBar: AppBar(
        toolbarHeight: 58,
        title: Text(
          s['estimateTitle'],
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: z.ink,
          ),
        ),
      ),
      body: ListView(
        key: const Key('estimate-detail'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          JobEstimateBanner(estimate: e),
          const SizedBox(height: ZSpace.sm),
          _OrderCard(job: job),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: ProPalette.tile(
                Theme.of(context).brightness == Brightness.dark,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s['estTotalSum'],
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: z.ink,
                    ),
                  ),
                ),
                Text(
                  ProKit.money(e.amountTenge),
                  key: const Key('estimate-detail-total'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                  ),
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

/// Order link card (ref 43-45): tile, order number + service, chevron back to the job.
class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final number = job.orderNumber;
    return Container(
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: z.outline.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        key: const Key('estimate-detail-order'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).maybePop(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.handyman_outlined,
                  color: z.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      number == null
                          ? job.serviceTitle
                          : s['orderNumberTitle'].replaceAll('{n}', number),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                    if (number != null)
                      Text(
                        job.serviceTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: z.muted,
                          height: 1.3,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: z.muted, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Works or materials as a table (refs 44/45): name, qty, price, sum with a tinted subtotal band.
/// Narrow screens fold qty and unit price under the name so nothing is cut.
class _Group extends StatelessWidget {
  const _Group(this.title, this.icon, this.lines, this.subtotalLabel);
  final String title;
  final IconData icon;
  final List<EstimateLine> lines;
  final String subtotalLabel;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtotal = lines.fold<int>(0, (a, l) => a + l.totalTenge);
    final head = TextStyle(fontSize: 12.5, color: z.ink.withValues(alpha: 0.7));
    const body = TextStyle(fontSize: 14);
    Text cell(String v, TextStyle st, TextAlign a) =>
        Text(v, style: st, textAlign: a);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 340;
          Widget row(
            Widget name,
            String qty,
            String price,
            String sum, {
            Color? bg,
          }) => Container(
            color: bg,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: name),
                if (wide) ...[
                  SizedBox(
                    width: 56,
                    child: cell(
                      qty,
                      body.copyWith(color: z.ink),
                      TextAlign.center,
                    ),
                  ),
                  SizedBox(
                    width: 78,
                    child: cell(
                      price,
                      body.copyWith(color: z.ink),
                      TextAlign.right,
                    ),
                  ),
                ],
                SizedBox(
                  width: 84,
                  child: cell(
                    sum,
                    body.copyWith(color: z.ink, fontWeight: FontWeight.w700),
                    TextAlign.right,
                  ),
                ),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(icon, color: z.primary, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                      ),
                    ),
                  ],
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: z.card,
                    border: Border.all(color: z.outline.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      row(
                        Text(s['estColName'], style: head),
                        s['estColQty'],
                        s['estColPrice'],
                        s['estColSum'],
                        bg: z.skeleton,
                      ),
                      for (final l in lines) ...[
                        row(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.title, style: body.copyWith(color: z.ink)),
                              if (!wide)
                                Text(
                                  '${l.qty} ${l.unit} × ${ProKit.money(l.unitPriceTenge)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: z.muted,
                                  ),
                                ),
                            ],
                          ),
                          '${l.qty} ${l.unit}',
                          ProKit.money(l.unitPriceTenge),
                          ProKit.money(l.totalTenge),
                        ),
                        Divider(
                          height: 1,
                          color: z.outline.withValues(alpha: 0.4),
                        ),
                      ],
                      Container(
                        color: ProPalette.tile(dark),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                subtotalLabel,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: z.ink,
                                ),
                              ),
                            ),
                            Text(
                              ProKit.money(subtotal),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: z.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
