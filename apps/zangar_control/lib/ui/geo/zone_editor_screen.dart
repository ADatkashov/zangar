import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../geo/geo_api.dart';
import '../admins/admin_parts.dart' show inlineButton;
import '../localization/loc.dart';
import '../wired/failure.dart';
import 'zone_scheme.dart';

const _presetColors = ['#8B5CF6', '#3B82F6', '#22C55E', '#F59E0B', '#EC4899', '#6B7280'];

/// Create (zone == null) or edit form of one service zone (slot 100). The outline is entered as coordinates and drawn on a
/// schematic (no base map); the area is computed by the server.
class ZoneEditorScreen extends StatefulWidget {
  const ZoneEditorScreen({
    super.key,
    required this.api,
    required this.catalog,
    required this.cities,
    required this.city,
    this.zone,
    this.editable = true,
    this.dirty,
  });
  final GeoApi api;
  final CatalogApi catalog;
  final List<CityAdminRow> cities;
  final String city;
  final GeoZone? zone;
  final bool editable;
  final ValueNotifier<bool>? dirty;

  @override
  State<ZoneEditorScreen> createState() => _ZoneEditorScreenState();
}

class _ZoneEditorScreenState extends State<ZoneEditorScreen> {
  late final _name = TextEditingController(text: widget.zone?.name);
  late final _color = TextEditingController(text: widget.zone?.color ?? _presetColors.first);
  late final _polygon = TextEditingController(text: polygonToText(widget.zone?.polygon ?? const []));
  late String _city = widget.city;
  late bool _active = widget.zone?.active ?? true;
  late bool _all = widget.zone?.allCategories ?? true;
  late final Set<String> _categoryIds = {...?widget.zone?.categoryIds};
  late final Map<String, bool> _districtSel = {for (final d in widget.zone?.districts ?? const <({String districtId, String nameRu, bool partial})>[]) d.districtId: d.partial};
  List<Category> _categories = const [];
  List<GeoDistrict> _districts = const [];
  bool _loading = true;
  bool _busy = false;
  bool _submitted = false;
  Object? _loadError;
  String? _error;

  bool get _editable => widget.editable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [_name, _color, _polygon]) {
      c.dispose();
    }
    super.dispose();
  }

  void _mark() {
    widget.dirty?.value = true;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final categories = await widget.catalog.categories();
      final districts = await widget.api.districts(city: _city);
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _districts = districts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e;
      });
    }
  }

  Future<void> _changeCity(String slug) async {
    setState(() {
      _city = slug;
      _districtSel.clear();
    });
    _mark();
    try {
      final districts = await widget.api.districts(city: slug);
      if (mounted && _city == slug) setState(() => _districts = districts);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(Loc.of(context), e));
    }
  }

  List<GeoVertex>? get _vertices => parsePolygonText(_polygon.text);
  bool get _polygonOk {
    final v = _vertices;
    return v != null && v.length >= 3 && v.length <= 200;
  }

  bool get _nameOk => _name.text.trim().isNotEmpty && _name.text.trim().length <= 80;
  bool get _colorOk => parseZoneColor(_color.text) != null;
  bool get _categoriesOk => _all || _categoryIds.isNotEmpty;
  bool get _valid => _nameOk && _colorOk && _polygonOk && _categoriesOk;

  Future<void> _save() async {
    final l = Loc.of(context);
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_valid || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.saveZone(
        widget.zone?.id,
        city: _city,
        name: _name.text.trim(),
        polygon: _vertices!,
        color: _color.text.trim().toUpperCase(),
        active: _active,
        allCategories: _all,
        categoryIds: _all ? const [] : _categoryIds.toList(),
        districts: [for (final e in _districtSel.entries) (districtId: e.key, partial: e.value)],
      );
      widget.dirty?.value = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l['gzSaved'])));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(String title, List<Widget> children, {String? key}) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.md),
    child: ZCard(
      key: key == null ? null : Key(key),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          ...children,
        ],
      ),
    ),
  );

  Widget _main(Loc l) {
    final cityItems = [for (final c in widget.cities) DropdownMenuItem(value: c.slug, child: Text(c.name(l.lang), overflow: TextOverflow.ellipsis))];
    return _card(l['gzName'], key: 'gz-main', [
      TextField(
        key: const Key('gz-f-name'),
        controller: _name,
        enabled: _editable && !_busy,
        maxLength: 80,
        onChanged: (_) => _mark(),
        decoration: InputDecoration(labelText: '${l['gzName']} *', isDense: true, counterText: '', errorText: _submitted && !_nameOk ? l['gzNameBad'] : null),
      ),
      const SizedBox(height: ZSpace.sm),
      DropdownButtonFormField<String>(
        key: const Key('gz-f-city'),
        initialValue: widget.cities.any((c) => c.slug == _city) ? _city : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: '${l['gzCity']} *', isDense: true),
        items: cityItems,
        onChanged: _editable && !_busy ? (v) => v == null ? null : _changeCity(v) : null,
      ),
      const SizedBox(height: ZSpace.sm),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              key: const Key('gz-f-color'),
              controller: _color,
              enabled: _editable && !_busy,
              maxLength: 7,
              onChanged: (_) => _mark(),
              decoration: InputDecoration(labelText: l['gzColor'], isDense: true, counterText: '', errorText: _submitted && !_colorOk ? l['gzColorBad'] : null),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Container(
            key: const Key('gz-f-color-preview'),
            margin: const EdgeInsets.only(top: 4),
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: parseZoneColor(_color.text) ?? Colors.transparent, borderRadius: BorderRadius.circular(8), border: Border.all(color: ZangarColors.of(context).muted)),
          ),
        ],
      ),
      Wrap(
        spacing: ZSpace.xs,
        children: [
          for (final c in _presetColors)
            InkResponse(
              key: Key('gz-preset-$c'),
              onTap: _editable && !_busy ? () {
                _color.text = c;
                _mark();
              } : null,
              child: Container(width: 28, height: 28, margin: const EdgeInsets.symmetric(vertical: 6), decoration: BoxDecoration(color: parseZoneColor(c), shape: BoxShape.circle)),
            ),
        ],
      ),
      SwitchListTile(
        key: const Key('gz-f-active'),
        contentPadding: EdgeInsets.zero,
        title: Text(l['gzStatus']),
        subtitle: Text(l['gzStatusHint']),
        value: _active,
        onChanged: _editable && !_busy ? (v) {
          _active = v;
          _mark();
        } : null,
      ),
    ]);
  }

  Widget _districtsCard(Loc l) => _card(l['gzDistrictsIncluded'], key: 'gz-districts', [
    if (_districts.isEmpty) Text(l['gzDistrictsNone'], key: const Key('gz-districts-none')),
    for (final d in _districts)
      Column(
        children: [
          CheckboxListTile(
            key: Key('gz-d-${d.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(d.nameRu),
            value: _districtSel.containsKey(d.id),
            onChanged: _editable && !_busy ? (v) {
              if (v == true) {
                _districtSel[d.id] = false;
              } else {
                _districtSel.remove(d.id);
              }
              _mark();
            } : null,
          ),
          if (_districtSel.containsKey(d.id))
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 40),
                child: FilterChip(
                  key: Key('gz-dp-${d.id}'),
                  label: Text(l['gzPartial']),
                  selected: _districtSel[d.id]!,
                  onSelected: _editable && !_busy ? (v) {
                    _districtSel[d.id] = v;
                    _mark();
                  } : null,
                ),
              ),
            ),
        ],
      ),
  ]);

  Widget _categoriesCard(Loc l) => _card(l['gzCategories'], key: 'gz-categories', [
    CheckboxListTile(
      key: const Key('gz-f-all'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(l['gzAllCategories']),
      value: _all,
      onChanged: _editable && !_busy ? (v) {
        _all = v ?? true;
        _mark();
      } : null,
    ),
    for (final c in _categories)
      CheckboxListTile(
        key: Key('gz-c-${c.id}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(c.title(l.lang)),
        value: _all || _categoryIds.contains(c.id),
        onChanged: _editable && !_busy && !_all ? (v) {
          v == true ? _categoryIds.add(c.id) : _categoryIds.remove(c.id);
          _mark();
        } : null,
      ),
    if (_submitted && !_categoriesOk) Text(l['gzCategoriesBad'], key: const Key('gz-categories-bad'), style: TextStyle(color: ZangarColors.of(context).danger)),
  ]);

  Widget _outline(Loc l) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final v = _vertices;
    return _card(l['gzPolygon'], key: 'gz-outline', [
      TextField(
        key: const Key('gz-f-polygon'),
        controller: _polygon,
        enabled: _editable && !_busy,
        minLines: 5,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        onChanged: (_) => _mark(),
        decoration: InputDecoration(helperText: l['gzPolygonHint'], helperMaxLines: 3, errorText: _submitted && !_polygonOk ? l['gzPolygonBad'] : null, errorMaxLines: 3),
      ),
      const SizedBox(height: ZSpace.xs),
      Text('${l['gzPoints']}: ${v?.length ?? 0}', key: const Key('gz-points'), style: t.bodySmall),
      if (v != null && v.length >= 3) ...[
        const SizedBox(height: ZSpace.sm),
        ZoneScheme(
          key: const Key('gz-f-scheme'),
          label: l['gzSchemeTitle'],
          zones: [(polygon: v, color: parseZoneColor(_color.text) ?? z.muted, active: true, selected: true)],
        ),
      ],
      const SizedBox(height: ZSpace.xs),
      Text(
        widget.zone == null ? l['gzServerArea'] : '${l['gzZoneArea']}: ${widget.zone!.areaKm2.toStringAsFixed(1)} ${l['gzKm2']}',
        key: const Key('gz-area'),
        style: t.bodySmall?.copyWith(color: z.muted),
      ),
      Text(l['gzSchemeNote'], style: t.bodySmall?.copyWith(color: z.muted)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final create = widget.zone == null;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, ZSpace.sm),
      child: Row(
        children: [
          IconButton(key: const Key('gz-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop(false)),
          Expanded(child: Text(create ? l['gzCreateTitle'] : l['gzEditTitle'], key: const Key('gz-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (_loading) {
      return Column(children: [header, const Expanded(child: Padding(padding: EdgeInsets.all(ZSpace.md), child: ZSkeleton(height: 160)))]);
    }
    if (_loadError != null) {
      return Column(children: [header, Expanded(child: ZErrorState(key: const Key('gz-f-error'), title: l['gzLoadFailed'], message: failureText(l, _loadError!), retryLabel: l['retry'], onRetry: _load))]);
    }
    final actions = Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
      if (_editable)
        FilledButton.icon(key: const Key('gz-save'), style: inlineButton, onPressed: _busy ? null : _save, icon: const Icon(Icons.check), label: Text(create ? l['gzSaveCreate'] : l['gzSave'])),
      OutlinedButton(key: const Key('gz-cancel'), style: inlineButton, onPressed: _busy ? null : () => Navigator.of(context).maybePop(false), child: Text(l['cancel'])),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_editable) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(l['gzReadOnly'], key: const Key('gz-readonly'))),
                    if (wide)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 3, child: _outline(l)),
                        const SizedBox(width: ZSpace.md),
                        Expanded(flex: 2, child: Column(children: [_main(l), _districtsCard(l), _categoriesCard(l)])),
                      ])
                    else ...[_main(l), _outline(l), _districtsCard(l), _categoriesCard(l)],
                    if (_error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_error!, key: const Key('gz-save-error'), style: TextStyle(color: ZangarColors.of(context).danger))),
                    actions,
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
