import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'strings.dart';

/// Read-only facts dialog of a service (shown when no editor is wired).
Future<void> showServiceFacts(
  BuildContext context,
  CatalogService c, {
  required String? Function(String? id) categoryTitle,
  required String Function(int) money,
}) async {
  final s = Strings.of(context);
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  Widget fact(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
        ),
        Flexible(
          child: Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(s['catServiceFacts']),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(c.title, style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            fact(s['spThCompany'], c.partnerName),
            fact(s['bizThCity'], c.city),
            fact(s['catThCategory'], categoryTitle(c.categoryId) ?? '—'),
            fact(s['catThPrice'], '${s['catFrom']} ${money(c.priceFrom)} ₸'),
            fact(
              s['catThStatus'],
              c.active ? s['catStPublished'] : s['catStHidden'],
            ),
            if (c.featured) fact(s['catFeatured'], '★'),
            if (c.createdAt != null)
              fact(s['catThCreated'], formatWhen(s.lang, c.createdAt!)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(s['close']),
        ),
      ],
    ),
  );
}
