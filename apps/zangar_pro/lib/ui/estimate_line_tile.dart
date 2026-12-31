import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'estimate_unit.dart';

/// One position of the estimate editor (ref 38): kind glyph, title with qty x price, line total and a menu.
/// The total shrinks instead of overflowing at 320 dp / 200 % text.
class EstimateLineTile extends StatelessWidget {
  const EstimateLineTile({
    super.key,
    required this.index,
    required this.line,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final EstimateLine line;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = ProKit.dark(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        key: Key('est-line-$index'),
        padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: z.outline.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: ProPalette.tile(dark),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                line.kind == EstimateLineKind.service
                    ? Icons.handyman_outlined
                    : Icons.layers_outlined,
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
                    line.title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    '${line.qty} ${unitLabel(s, line.unit)} · ${ProKit.money(line.unitPriceTenge)}',
                    style: TextStyle(fontSize: 13.5, color: z.muted, height: 1.3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 96),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  ProKit.money(line.totalTenge),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                  ),
                ),
              ),
            ),
            PopupMenuButton<bool>(
              key: Key('est-line-menu-$index'),
              icon: Icon(Icons.more_horiz, color: z.muted, size: 24),
              onSelected: (edit) => edit ? onEdit() : onDelete(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: Key('est-line-edit-$index'),
                  value: true,
                  child: Text(s['editLine']),
                ),
                PopupMenuItem(
                  key: Key('est-line-delete-$index'),
                  value: false,
                  child: Text(s['deleteLine']),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
