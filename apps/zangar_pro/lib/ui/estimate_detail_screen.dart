import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'estimate_pending_card.dart';
import 'job_estimate_banner.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'estimate_unit.dart';

/// Dedicated estimate screen (refs 43/44/45): status banner, order link, itemised
/// works and materials, total. Real estimate data only; cancelling is the existing withdraw.
class EstimateDetailScreen extends StatelessWidget {
  const EstimateDetailScreen({
    super.key,
    required this.estimate,
    required this.job,
    this.onWithdraw,
    this.onRevise,
  });
  final Estimate estimate;
  final Job job;
  final Future<void> Function()? onWithdraw;

  /// Ref 45: opens the editor for a new estimate after a rejection.
  final VoidCallback? onRevise;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final e = estimate;
    final works = e.lines.where((l) => l.kind == EstimateLineKind.service);
    final mats = e.lines.where((l) => l.kind == EstimateLineKind.material);
    final groups = <Widget>[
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
    ];
    final pending = e.status == EstimateStatus.proposed;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        title: Text(
          s['estimateTitle'],
          style: TextStyle(
            fontFamily: zV31FontFamily,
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
          const SizedBox(height: ZSpace.sm),
          if (pending)
            EstimatePendingCard(estimate: e, details: groups)
          else ...[
            Text(
              s['estComposition'],
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(e.title, style: t.bodyMedium?.copyWith(color: z.muted)),
            if (e.note != null && e.note!.isNotEmpty)
              Text(e.note!, style: t.bodyMedium?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.xs),
            ...groups,
            _TotalBand(e.amountTenge),
            if (e.status == EstimateStatus.approved &&
                job.customerName != null) ...[
              const SizedBox(height: ZSpace.sm),
              _ClientTile(job.customerName!),
            ],
          ],
        ],
      ),
      bottomNavigationBar: _actions(context, s),
    );
  }

  /// The pinned action of refs 43 (cancel) and 45 (new estimate).
  Widget? _actions(BuildContext context, Strings s) {
    final Widget button;
    if (estimate.status == EstimateStatus.proposed && onWithdraw != null) {
      button = OutlinedButton(
        key: const Key('estimate-detail-cancel'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
        ),
        onPressed: () async {
          final nav = Navigator.of(context);
          await onWithdraw!();
          nav.pop();
        },
        child: Text(s['estCancel']),
      );
    } else if (estimate.status == EstimateStatus.rejected && onRevise != null) {
      button = FilledButton.icon(
        key: const Key('estimate-detail-revise'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: ProKit.ctaOf(context),
          foregroundColor: ProKit.onCtaOf(context),
        ),
        onPressed: onRevise,
        icon: const Icon(Icons.edit_outlined, size: 22),
        label: Text(s['newEstimateAfterReject']),
      );
    } else {
      return null;
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: button,
      ),
    );
  }
}

class _TotalBand extends StatelessWidget {
  const _TotalBand(this.amountTenge);
  final int amountTenge;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ProPalette.tile(Theme.of(context).brightness == Brightness.dark),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              s['estTotalSum'],
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: z.ink,
              ),
            ),
          ),
          Text(
            ProKit.money(amountTenge),
            key: const Key('estimate-detail-total'),
            style: TextStyle(
              fontFamily: zV31FontFamily,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: z.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ref 44: who approved. The approval time has no contract field.
class _ClientTile extends StatelessWidget {
  const _ClientTile(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: z.skeleton,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.person_outline, color: z.primary, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['customer'],
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(name, style: t.bodySmall),
              ],
            ),
          ),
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
          final roomy = box.maxWidth >= 440;
          final text = roomy ? body : body.copyWith(fontSize: 12.5);
          Widget row(
            Widget name,
            String qty,
            String price,
            String sum, {
            Color? bg,
          }) => Container(
            color: bg,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: name),
                if (wide) ...[
                  SizedBox(
                    width: roomy ? 56 : 52,
                    child: cell(
                      qty,
                      text.copyWith(color: z.ink),
                      TextAlign.center,
                    ),
                  ),
                  SizedBox(
                    width: roomy ? 78 : 66,
                    child: cell(
                      price,
                      text.copyWith(color: z.ink),
                      TextAlign.right,
                    ),
                  ),
                ],
                SizedBox(
                  width: roomy ? 84 : 70,
                  child: cell(
                    sum,
                    text.copyWith(color: z.ink, fontWeight: FontWeight.w700),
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
                        fontFamily: zV31FontFamily,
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
                              Text(l.title, style: text.copyWith(color: z.ink)),
                              if (!wide)
                                Text(
                                  '${l.qty} ${unitLabel(s, l.unit)} × ${ProKit.money(l.unitPriceTenge)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: z.muted,
                                  ),
                                ),
                            ],
                          ),
                          '${l.qty} ${unitLabel(s, l.unit)}',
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
                          vertical: 8,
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
