import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_api.dart';
import '../../home/home_models.dart';
import '../localization/loc.dart';
import 'collection_services.dart';
import 'home_list_tab.dart';
import 'home_parts.dart';
import 'publication_window.dart';
import 'trio_fields.dart';

/// Create/edit of a curated collection, hosted by a full-page route.
class CollectionForm extends StatefulWidget {
  const CollectionForm({super.key, required this.api, required this.directory, required this.probe, this.collection});
  final HomeManagementApi api;
  final HomeDirectory directory;
  final DirtyProbe probe;
  final HomeCollection? collection;

  @override
  State<CollectionForm> createState() => _CollectionFormState();
}

class _CollectionFormState extends State<CollectionForm> {
  late final _initial = widget.collection ?? HomeCollection(section: homeCollectionSections.first);
  late final _titles = TrioText(_initial.titleRu, _initial.titleKk, _initial.titleEn);
  late final _sort = TextEditingController(text: '${_initial.sortOrder}');
  late String _section = _initial.section;
  late String? _city = _initial.city;
  late bool _active = _initial.active;
  late DateTime? _from = _initial.startsAt;
  late DateTime? _to = _initial.endsAt;
  late List<CollectionService> _services = List.of(_initial.services);
  late final String _baseline = _snapshot();
  bool _busy = false;
  String? _error;

  String _snapshot() => [
    _section,
    _city,
    _active,
    _from,
    _to,
    _sort.text,
    for (final c in _titles.controllers) c.text,
    for (final s in _services) s.id,
  ].join('|');

  @override
  void initState() {
    super.initState();
    _baseline; // taken before the first edit
    widget.probe.check = () => mounted && _snapshot() != _baseline;
  }

  @override
  void dispose() {
    _titles.dispose();
    _sort.dispose();
    super.dispose();
  }

  int? get _order => int.tryParse(_sort.text.trim(), radix: 10);
  bool get _cityMismatch => _city != null && _services.any((s) => s.city != _city);
  bool get _valid => _order != null && _titles.consistent && homePeriodValid(_from, _to) && !_cityMismatch;

  Future<void> _save() async {
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.saveCollection(HomeCollection(
        id: _initial.id,
        section: _section,
        city: _city,
        titleRu: _titles.ru,
        titleKk: _titles.kk,
        titleEn: _titles.en,
        active: _active,
        startsAt: _from,
        endsAt: _to,
        sortOrder: _order!,
        services: _services,
      ));
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = homeErrorText(l, e);
        });
      }
    }
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    const gap = SizedBox(height: ZSpace.md);
    return SingleChildScrollView(
      key: const Key('home-collection-form'),
      padding: const EdgeInsets.all(ZSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l[widget.collection == null ? 'hmCreateCollection' : 'hmEditCollection'], style: t.titleLarge),
          gap,
          Text(l['hmBlock'], style: t.labelLarge),
          const SizedBox(height: ZSpace.xs),
          Wrap(
            spacing: ZSpace.xs,
            runSpacing: ZSpace.xs,
            children: [
              for (final section in homeCollectionSections)
                ChoiceChip(
                  key: Key('home-col-section-$section'),
                  label: Text(l['hm.sec.$section']),
                  selected: _section == section,
                  onSelected: (_) => setState(() => _section = section),
                ),
            ],
          ),
          gap,
          HomeCityField(
            key: const Key('home-col-city'),
            value: _city,
            cities: widget.directory.cities,
            nullLabel: l['hmAllCities'],
            onChanged: (v) => setState(() => _city = v),
          ),
          gap,
          TrioFields(
            keyPrefix: 'home-col-title',
            caption: l['hmTitles'],
            text: _titles,
            maxLength: HomeCollection.maxTitle,
            onChanged: _changed,
          ),
          SwitchListTile(
            key: const Key('home-col-active'),
            contentPadding: EdgeInsets.zero,
            title: Text(l['hmActive']),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          PublicationWindow(
            keyPrefix: 'home-col-window',
            startsAt: _from,
            endsAt: _to,
            onChanged: (from, to) => setState(() {
              _from = from;
              _to = to;
            }),
          ),
          gap,
          TextField(
            key: const Key('home-col-sort'),
            controller: _sort,
            keyboardType: TextInputType.number,
            onChanged: (_) => _changed(),
            decoration: InputDecoration(
              labelText: l['hmSortOrder'],
              isDense: true,
              errorText: _order == null ? l['wholeNumber'] : null,
            ),
          ),
          gap,
          CollectionServices(
            services: _services,
            directory: widget.directory,
            city: _city,
            onChanged: (v) => setState(() => _services = v),
          ),
          gap,
          if (_error != null) ...[
            Text(_error!, key: const Key('home-form-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
            const SizedBox(height: ZSpace.sm),
          ],
          FilledButton(key: const Key('home-col-save'), onPressed: _valid && !_busy ? _save : null, child: Text(l['hmSave'])),
        ],
      ),
    );
  }
}
