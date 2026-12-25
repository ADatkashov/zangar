import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_colors.dart';
import 'strings.dart';

import 'service_wizard_layout.dart';

class ServiceCategoryStep extends StatelessWidget {
  const ServiceCategoryStep({
    super.key,
    required this.search,
    required this.categories,
    required this.categoriesLoaded,
    required this.category,
    required this.invalid,
    required this.onSearch,
    required this.onSelect,
  });
  final TextEditingController search;
  final List<ServiceCategory> categories;
  final bool categoriesLoaded;
  final String? category;
  final Set<String> invalid;
  final VoidCallback onSearch;
  final ValueChanged<String> onSelect;
  IconData _categoryIcon(ServiceCategory c) => serviceCategoryIcon('${c.titleRu} ${c.titleEn}');

  /// Ref 34: electrics are orange, the garden green, the rest violet.
  Color _categoryColor(IconData icon, ZangarColors z) => icon == Icons.bolt_outlined
      ? const Color(0xFFF59E0B)
      : icon == Icons.yard_outlined
      ? BizColors.successStrong
      : z.primary;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final q = search.text.trim().toLowerCase();
    final shown = [
      for (final c in categories)
        if (q.isEmpty || c.title(s.lang).toLowerCase().contains(q)) c,
    ];
    return wizardCard(context, Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizPickCategory']),
        TextField(
          key: const Key('wiz-category-search'),
          controller: search,
          onChanged: (_) => onSearch(),
          decoration: InputDecoration(
            hintText: s['svcCategorySearch'],
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: z.primaryContainer.withValues(alpha: .5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        if (!categoriesLoaded)
          const Padding(
            padding: EdgeInsets.all(ZSpace.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          for (final c in shown) ...[_categoryTile(context, c, z, s), const SizedBox(height: ZSpace.sm)],
        if (invalid.contains('category'))
          Text(
            s['wizPickCategoryFirst'],
            key: const Key('wiz-category-error'),
            style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
          ),
      ],
    ));
  }

  Widget _categoryTile(BuildContext context, ServiceCategory c, ZangarColors z, Strings s) {
    final selected = category == c.id;
    return Material(
      color: selected ? z.primaryContainer : z.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('wiz-category-${c.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => onSelect(c.id),
        child: Ink(
          decoration: BoxDecoration(
            color: ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? z.primary : z.outline.withValues(alpha: .6), width: selected ? 1.5 : 1),
          ),
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm + 2),
          child: Row(
            children: [
              Icon(_categoryIcon(c), color: _categoryColor(_categoryIcon(c), z), size: 28),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Text(
                  c.title(s.lang),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (selected) ...[Icon(Icons.check_circle, color: z.primary), const SizedBox(width: ZSpace.sm)],
              Icon(Icons.chevron_right, color: z.ink),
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
