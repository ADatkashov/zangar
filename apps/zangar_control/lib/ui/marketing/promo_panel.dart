import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';

String promoDiscount(MktPromoRow r) => r.kind == 'percent' ? '−${r.value}%' : '−${tenge(r.value)}';

/// The panel of the chosen promo code (Figma 127:246978): its terms as the server returns them and a plain sentence of
/// what it gives. Editing is on the card screen the button opens.
class PromoPanel extends StatelessWidget {
  const PromoPanel({super.key, required this.row, this.onOpen});
  final MktPromoRow row;
  final void Function(String id)? onOpen;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final aud = const {'first_order', 'repeat_order'}.contains(row.audienceRule) ? row.audienceRule : 'any';
    final open = onOpen;
    return Container(
      key: const Key('mp-panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(row.code, style: ZV31Text.title.copyWith(color: z.ink, fontSize: 22)),
          Text(codeLabel(l, 'mcSt', row.status), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 12),
          ZV31SummaryLine(label: l['prKind'], value: codeLabel(l, 'mcPromoKind', row.kind)),
          ZV31SummaryLine(label: l['mcThDiscount'], value: promoDiscount(row)),
          ZV31SummaryLine(label: l['mcThPeriod'], value: '${shortDate(row.startsAt)} – ${shortDate(row.endsAt)}'),
          ZV31SummaryLine(
            label: l['mcThUsed'],
            value: '${spaced(row.used)}${row.totalLimit == null ? '' : ' / ${spaced(row.totalLimit!)}'}',
          ),
          ZV31SummaryLine(label: l['prPerUser'], value: '${row.perUserLimit}'),
          if (row.minOrderTenge > 0) ZV31SummaryLine(label: l['mcPromoMinOrder'], value: tenge(row.minOrderTenge)),
          if (row.budgetTenge != null) ...[
            ZV31SummaryLine(label: l['mcPromoBudget'], value: tenge(row.budgetTenge!)),
            ZV31SummaryLine(label: l['mcPromoSpent'], value: tenge(row.spentTenge)),
          ],
          const SizedBox(height: 16),
          Text(l['mcPreviewTitle'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusCard)),
            child: Row(
              children: [
                Icon(Icons.card_giftcard, size: 20, color: z.onPrimarySoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l['mcPreview.$aud'].replaceAll('{amount}', promoDiscount(row)).replaceAll('{code}', row.code),
                    style: ZV31Text.body.copyWith(color: z.onPrimarySoft),
                  ),
                ),
              ],
            ),
          ),
          if (open != null) ...[
            const SizedBox(height: 16),
            ZV31Button(key: const Key('mp-open'), label: l['mcOpenPromo'], style: ZV31ButtonStyle.secondary, onPressed: () => open(row.id)),
          ],
        ],
      ),
    );
  }
}
