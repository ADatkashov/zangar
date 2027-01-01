import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_v31.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';

/// Step 1 (BZ-V3-092): a two-column grid of the server categories. The catalog has no category
/// images, so each card keeps the picture area with a plain glyph.
class ServiceCategoryStep extends StatelessWidget {
  const ServiceCategoryStep({
    super.key,
    required this.search,
    required this.categories,
    required this.categoriesLoaded,
    required this.onRetry,
    required this.category,
    required this.invalid,
    required this.onSearch,
    required this.onSelect,
  });
  final TextEditingController search;
  final List<ServiceCategory> categories;
  final bool categoriesLoaded;
  final VoidCallback onRetry;
  final String? category;
  final Set<String> invalid;
  final VoidCallback onSearch;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final q = search.text.trim().toLowerCase();
    final shown = [
      for (final c in categories)
        if (q.isEmpty || c.title(s.lang).toLowerCase().contains(q)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizSCategory']),
        ServiceSearchField(key: const Key('wiz-category-search'), controller: search, hint: s['svcCategorySearch'], onChanged: (_) => onSearch()),
        const SizedBox(height: 12),
        if (invalid.contains('category'))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(s['wizPickCategoryFirst'], key: const Key('wiz-category-error'), style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
          ),
        if (!categoriesLoaded)
          const Padding(padding: EdgeInsets.all(ZSpace.lg), child: Center(child: CircularProgressIndicator()))
        else if (categories.isEmpty) ...[
          Text(s['loadFailedBody'], textAlign: TextAlign.center),
          TextButton(key: const Key('wiz-category-retry'), onPressed: onRetry, child: Text(s['retry'])),
        ] else
          LayoutBuilder(
            builder: (context, box) {
              final two = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 280;
              final width = two ? (box.maxWidth - 10) / 2 : box.maxWidth;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [for (final c in shown) SizedBox(width: width, child: _card(context, c, s, z))],
              );
            },
          ),
      ],
    );
  }

  Widget _card(BuildContext context, ServiceCategory c, Strings s, ZV31 z) {
    final selected = category == c.id;
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: selected ? z.primary : z.divider)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('wiz-category-${c.id}'),
          onTap: () => onSelect(c.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 104, color: z.surfaceAlt, child: Icon(serviceCategoryIcon('${c.titleRu} ${c.titleEn}'), size: 36, color: z.inkMuted)),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? z.primary : z.controlBorder),
                      const SizedBox(width: 8),
                      Expanded(child: Text(c.title(s.lang), style: ZV31Text.body.copyWith(color: z.ink))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon for a catalog category by its (ru/en) title; generic when unknown.
IconData serviceCategoryIcon(String title) {
  final t = title.toLowerCase();
  if (t.contains('сантех') || t.contains('plumb')) return Icons.plumbing;
  if (t.contains('электр') || t.contains('electr')) {
    return Icons.bolt_outlined;
  }
  if (t.contains('кондиц') || t.contains('climate') || t.contains('air')) {
    return Icons.ac_unit;
  }
  if (t.contains('отдел') || t.contains('finish')) {
    return Icons.format_paint_outlined;
  }
  if (t.contains('ремонт') || t.contains('repair')) {
    return Icons.build_outlined;
  }
  if (t.contains('техник') || t.contains('appliance')) {
    return Icons.kitchen_outlined;
  }
  if (t.contains('мебел') || t.contains('furnit')) {
    return Icons.chair_outlined;
  }
  if (t.contains('сад') || t.contains('garden')) return Icons.yard_outlined;
  if (t.contains('уборк') || t.contains('clean')) {
    return Icons.cleaning_services_outlined;
  }
  return Icons.category_outlined;
}
