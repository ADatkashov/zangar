import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'estimate_unit.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// «1 × 4 000 ₸» / «2 м × 750 ₸»: pieces need no unit.
String lineQuantity(Strings s, EstimateLine l) => l.unit == unitPieces ? '${l.qty}' : '${l.qty} ${unitLabel(s, l.unit)}';

/// One position of the estimate editor: name, kind and quantity x price, line total. A tap opens the position sheet
/// (where it is also deleted). The total drops under the name when both do not fit.
class EstimateLineTile extends StatelessWidget {
  const EstimateLineTile({super.key, required this.index, required this.line, required this.onEdit});

  final int index;
  final EstimateLine line;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final kind = line.kind == EstimateLineKind.service ? s['lineService'] : s['lineMaterial'];
    return InkWell(
      key: Key('est-line-$index'),
      onTap: onEdit,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(line.title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                        Text(
                          '$kind · ${lineQuantity(s, line)} × ${ProKit.money(line.unitPriceTenge)}',
                          style: ZV31Text.caption.copyWith(color: z.inkMuted),
                        ),
                      ],
                    ),
                    Text(ProKit.money(line.totalTenge), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
