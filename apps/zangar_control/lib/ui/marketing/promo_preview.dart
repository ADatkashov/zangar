import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/loc.dart';
import 'marketing_format.dart';
import '../control_palette.dart';

/// Coupon preview (ref-010) built only from the entered or stored values.
class PromoPreview extends StatelessWidget {
  const PromoPreview({super.key, required this.code, required this.kind, required this.value, required this.minOrderTenge});
  final String code, kind;
  final int? value;
  final int minOrderTenge;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    const violet = controlViolet;
    final amount = value == null ? '—' : (kind == 'percent' ? '−$value%' : '−${tenge(value!)}');
    return Container(
      key: const Key('pr-preview'),
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        color: violet.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: violet.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        const Icon(Icons.local_offer_outlined, color: violet),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(code.isEmpty ? '—' : code, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (minOrderTenge > 0) Text('${l['mcPromoMinOrder']}: ${tenge(minOrderTenge)}', style: t.bodySmall),
          ]),
        ),
        Text(amount, style: t.titleMedium?.copyWith(color: violet, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
