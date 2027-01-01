import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'media/beauty_media.dart';
import 'service_editor.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.api, this.media = const BeautyMedia()});
  final BeautyApi api;
  final BeautyMedia media;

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
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => ServiceEditor(api: widget.api, service: service, media: widget.media)));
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
          final add = FilledButton(key: const Key('add-service'), onPressed: () => _edit(null), child: Text(s['addService']));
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
                  icon: ZV31Glyph.list,
                  title: service.title,
                  subtitle: [
                    '${service.minutes} ${s['min']}',
                    if (service.buffer > 0) '${s['buffer']} ${service.buffer}',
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
