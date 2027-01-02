import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'service_editor.dart';

/// The row icon of BZ-V3-167 by the seeded category (services/beauty V2__beauty_core.sql): the catalog read
/// carries no code, the ids are fixed.
ZV31Glyph categoryGlyph(String? categoryId) => switch (categoryId) {
      '00000000-0000-4000-8000-000000000101' => ZV31Glyph.comb,
      '00000000-0000-4000-8000-000000000102' => ZV31Glyph.scissors,
      '00000000-0000-4000-8000-000000000103' => ZV31Glyph.spray,
      '00000000-0000-4000-8000-000000000104' => ZV31Glyph.nails,
      '00000000-0000-4000-8000-000000000105' => ZV31Glyph.brow,
      '00000000-0000-4000-8000-000000000106' => ZV31Glyph.care,
      '00000000-0000-4000-8000-000000000107' => ZV31Glyph.makeup,
      '00000000-0000-4000-8000-000000000108' => ZV31Glyph.spa,
      _ => ZV31Glyph.list,
    };

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  int _revision = 0;
  String? _category;

  /// Category names are decoration: without them the list is simply not split.
  Future<(List<SalonService>, List<Category>)> _load(String lang) async {
    final services = await widget.api.services();
    final categories = await widget.api.categories(lang).catchError((Object _) => <Category>[]);
    return (services, categories);
  }

  Future<void> _edit(SalonService? service) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => ServiceEditor(api: widget.api, service: service)));
    if ((saved ?? false) && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['services'],
      body: BeautyLoad<(List<SalonService>, List<Category>)>(
        key: ValueKey(_revision),
        load: () => _load(s.lang),
        builder: (context, data, _) {
          final (services, categories) = data;
          final z = ZV31.of(context);
          final add = FilledButton.icon(
              key: const Key('add-service'),
              onPressed: () => _edit(null),
              icon: const ZV31Icon(ZV31Glyph.plus, size: 20),
              label: Text(s['addService']));
          if (services.isEmpty) return BeautyList(children: [SizedBox(height: 320, child: ZEmptyState(title: s['noServices'])), add]);
          final used = [for (final c in categories) if (services.any((x) => x.categoryId == c.id)) c];
          final category = used.any((c) => c.id == _category) ? _category : null;
          final options = <(String?, String)>[(null, s['fAll']), for (final c in used) (c.id, c.title)];
          return BeautyList(children: [
            if (used.length > 1)
              SalonChips(
                keys: [for (final (id, _) in options) Key('category-${id ?? 'all'}')],
                labels: [for (final (_, name) in options) name],
                selected: {options.indexWhere((o) => o.$1 == category)},
                onSelected: (i) => setState(() => _category = options[i].$1),
              ),
            SalonDivided([
              for (final service in services.where((x) => category == null || x.categoryId == category))
                ZV31ListRow(
                  key: Key('service-${service.id}'),
                  icon: categoryGlyph(service.categoryId),
                  title: service.title,
                  subtitle: [
                    '${service.minutes} ${s['min']}',
                    s[service.suspended ? 'blocked' : (service.active ? 'active' : 'hidden')].toLowerCase(),
                  ].join(' · '),
                  trailing: visitPrice(s, service.priceFrom, service.price),
                  onTap: () => _edit(service),
                ),
            ]),
            if (services.any((x) => x.suspended))
              Text(s['blockedNote'], style: ZV31Text.caption.copyWith(color: z.dangerFg)),
            add,
          ]);
        },
      ),
    );
  }
}
