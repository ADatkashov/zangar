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
    final t = Theme.of(context).textTheme;
    return BeautyPage(
      title: s['services'],
      bottom: FilledButton.icon(
        key: const Key('add-service'),
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: Text(s['addService']),
      ),
      body: BeautyLoad<(List<SalonService>, List<Category>)>(
        key: ValueKey(_revision),
        load: () => _load(s.lang),
        builder: (context, data, _) {
          final (services, categories) = data;
          if (services.isEmpty) return BeautyList(children: [SizedBox(height: 360, child: ZEmptyState(title: s['noServices']))]);
          final used = [for (final c in categories) if (services.any((x) => x.categoryId == c.id)) c];
          final category = used.any((c) => c.id == _category) ? _category : null;
          return BeautyList(children: [
            if (used.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (id, name) in [(null, '${s['allCategories']} ${services.length}'), for (final c in used) (c.id, c.title)])
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.sm),
                      child: ChoiceChip(
                        key: Key('category-${id ?? 'all'}'),
                        label: Text(name),
                        showCheckmark: false,
                        selected: category == id,
                        onSelected: (_) => setState(() => _category = id),
                      ),
                    ),
                ]),
              ),
            BeautyRows(children: [
              for (final service in services.where((x) => category == null || x.categoryId == category))
                BeautyRow(
                  key: Key('service-${service.id}'),
                  icon: Icons.content_cut,
                  title: service.title,
                  subtitle:
                      '${service.minutes} ${s['min']}${service.buffer > 0 ? ' · ${s['buffer']} ${service.buffer}' : ''}',
                  onTap: () => _edit(service),
                  trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(service.priceFrom ? '${s['from']} ${money(service.price)}' : money(service.price),
                        style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    service.suspended
                        ? BeautyChip(s['blocked'], statusColors(context, 'disputed'))
                        : BeautyChip(s[service.active ? 'active' : 'hidden'],
                            statusColors(context, service.active ? 'succeeded' : 'none')),
                  ]),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
