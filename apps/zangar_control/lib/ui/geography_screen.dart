import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/unsaved_guard.dart';
import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../geo/geo_api.dart';
import 'catalog/catalog_v31.dart';
import 'people_v31.dart';
import 'geo/geo_coverage_view.dart';
import 'geo/geo_zones_view.dart';
import 'localization/loc.dart';
import 'wired/derive.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'strings.dart';

/// Geography section (slot 097): the read-only admin city dictionary with geo
/// boxes. Editing city settings (098) and coverage zones (099) have no contract
/// and stay blocked in the matrix — this screen never mutates geo config.
class GeographyScreen extends StatefulWidget {
  const GeographyScreen({super.key, required this.api, this.geo, this.access, this.onGoHome, this.onGoSettings});
  final CatalogApi api;

  /// Zones, districts and coverage (slots 099-101). Derived from the HTTP catalog client when not injected.
  final GeoApi? geo;
  final ControlAccess? access;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<GeographyScreen> createState() => _GeographyScreenState();
}

class _GeographyScreenState extends State<GeographyScreen> {
  List<CityAdminRow>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();
  int _tab = 0; // 0 cities, 1 zones, 2 coverage
  late final GeoApi? _geo = widget.geo ?? deriveGeo(widget.api);

  /// The city in the desktop panel; null is the first of the list.
  String? _selected;

  /// Bumped after a save, so the panel takes the reloaded values.
  int _revision = 0;
  bool _dirty = false;
  static final _drafts = Expando<PanelDraft>();

  /// A context below the V3.1 theme, for the builders of this state.
  BuildContext? _themed;

  @override
  void initState() {
    super.initState();
    final draft = _drafts[widget.api];
    if (draft != null) {
      _selected = draft.id;
      _dirty = true;
    }
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.adminCities();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  static String _coord(double? v) => v == null ? '—' : v.toStringAsFixed(4);

  Future<void> _showCity(Strings s, CityAdminRow c) async {
    // A full page inside the shell (reference: «Настройки города»), not a sheet.
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => UnsavedChangesGuard(child: _CitySheet(api: widget.api, city: c))),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _selectCity(String slug) async {
    if (slug == _selected) return;
    if (_dirty && await confirmDiscard(context) != true) return;
    if (!mounted) return;
    _drafts[widget.api] = null;
    setState(() {
      _dirty = false;
      _selected = slug;
    });
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    AccessScope.maybeOf(context); // zone editing follows the operator's permissions once they arrive
    final all = _items;
    final q = _query.trim().toLowerCase();
    final visible = [
      for (final c in all ?? const <CityAdminRow>[])
        if (q.isEmpty || '${c.nameRu} ${c.nameKk} ${c.nameEn} ${c.slug}'.toLowerCase().contains(q)) c,
    ];
    final refresh = IconButton(
      key: const Key('geo-refresh'),
      tooltip: s['refresh'],
      onPressed: _loading ? null : _load,
      icon: const Icon(Icons.refresh),
    );
    final tabs = _geo == null
        ? null
        : Wrap(
            spacing: 8,
            children: [
              for (final (i, k) in ['gzTabCities', 'gzTabZones', 'gzTabCoverage'].indexed)
                V31Chip(key: Key('geo-tab-$i'), label: Loc.of(context)[k], selected: _tab == i, onTap: () => setState(() => _tab = i)),
            ],
          );
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, bounds) {
          _themed = context;
          final framed = isFramed(context, bounds.maxWidth);
          final body = _tab > 0 && _geo != null
              ? _geoTab(s, all)
              : _loading && all == null
              ? ListView(
                  padding: EdgeInsets.all(framed ? 0 : ZSpace.md),
                  children: [ZV31Skeleton(label: s['tabGeography'], hero: false)],
                )
              : (_error != null && all == null)
              ? _errorBody(s)
              : framed
              ? _tableBody(s, all ?? const [], visible, tabs == null ? refresh : null)
              : _listBody(s, all ?? const [], visible);
          if (framed) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tabs != null) ...[
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: tabs), refresh]),
                    const SizedBox(height: 12),
                  ],
                  Expanded(child: body),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: s['tabGeography'], subtitle: s['geoSubtitle'], actions: [refresh]),
              if (tabs != null) Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), child: tabs),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  Widget _geoTab(Strings s, List<CityAdminRow>? all) {
    if (all == null) return _loading ? const Center(child: CircularProgressIndicator()) : _errorBody(s);
    final cities = [for (final c in all) if (c.active) c];
    if (cities.isEmpty) {
      return SingleChildScrollView(child: ZV31State.empty(key: const Key('geo-no-cities'), title: Loc.of(context)['gzNoCities']));
    }
    return _tab == 1
        ? GeoZonesView(key: const Key('geo-zones'), api: _geo!, catalog: widget.api, cities: cities, canEdit: ControlAccess.canEditCatalog(widget.access))
        : GeoCoverageView(key: const Key('geo-coverage'), api: _geo!, cities: cities);
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return SingleChildScrollView(
      child: ZV31State.error(key: const Key('geo-error'), title: s['dirFailed'], action: s['retry'], onAction: _load),
    );
  }

  Widget _searchField(Strings s) => PSearch(
    key: const Key('geo-search'),
    controller: _search,
    hint: s['geoSearchHint'],
    onChanged: (v) => setState(() => _query = v),
  );

  PTag _status(CityAdminRow c) => PTag(
    tone: c.active ? PTone.success : PTone.neutral,
    label: catText(_themed!, c.active ? 'active' : 'off'),
  );

  /// Desktop (127:246827): the city table with the selected city's form beside it.
  Widget _tableBody(Strings s, List<CityAdminRow> all, List<CityAdminRow> visible, Widget? refresh) {
    final context = _themed!;
    final z = ZV31.of(context);
    final selected = visible.where((c) => c.slug == _selected).firstOrNull ?? visible.firstOrNull;
    final editable = AccessScope.can(context, Perm.catalogWrite);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (refresh == null)
                _searchField(s)
              else
                Row(children: [Expanded(child: _searchField(s)), const SizedBox(width: 8), refresh]),
              const SizedBox(height: 12),
              Expanded(
                child: visible.isEmpty
                    ? SingleChildScrollView(child: ZV31State.empty(key: const Key('geo-empty'), title: s['geoEmpty']))
                    : ListView(
                        key: const Key('geo-scroll'),
                        children: [
                          V31Table(
                            columns: [
                              V31Column(catText(context, 'city'), flex: 1),
                              V31Column(catText(context, 'code'), width: 130),
                              V31Column(catText(context, 'centre'), width: 210),
                              V31Column(catText(context, 'status'), width: 140),
                            ],
                            rows: [
                              for (final c in visible)
                                V31Row(
                                  key: Key('geo-city-${c.slug}'),
                                  selected: c.slug == selected?.slug,
                                  onTap: () => _selectCity(c.slug),
                                  cells: [
                                    V31Cell(c.name(s.lang), strong: true, sub: '${c.nameKk} · ${c.nameEn}'),
                                    V31Cell(c.slug),
                                    V31Cell(
                                      c.centerLat != null && c.centerLon != null
                                          ? '${c.centerLat!.toStringAsFixed(3)}, ${c.centerLon!.toStringAsFixed(3)}'
                                          : '—',
                                    ),
                                    _status(c),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${s['ordersShown']}: ${visible.length} · ${catText(context, 'total')}: ${all.length}, '
                            '${catText(context, 'activeCount')}: ${all.where((c) => c.active).length}, '
                            '${catText(context, 'boxed')}: ${all.where((c) => c.hasBox).length}',
                            key: const Key('geo-shown'),
                            style: ZV31Text.caption.copyWith(color: z.inkMuted),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        if (selected != null) ...[const SizedBox(width: 16), _cityPanel(s, selected, editable)],
      ],
    );
  }

  Widget _cityPanel(Strings s, CityAdminRow c, bool editable) {
    if (!editable) {
      return V31Panel(
        key: const Key('geo-panel'),
        children: [
          Text(c.name(s.lang), style: ZV31Text.subtitle.copyWith(color: ZV31.of(_themed!).ink)),
          PLine(catText(_themed!, 'code'), c.slug),
          PLine(catText(_themed!, 'centreLat'), _coord(c.centerLat)),
          PLine(catText(_themed!, 'centreLon'), _coord(c.centerLon)),
          PLine(catText(_themed!, 'status'), catText(_themed!, c.active ? 'active' : 'off')),
        ],
      );
    }
    final draft = _drafts[widget.api];
    return SizedBox(
      key: const Key('geo-panel'),
      width: kCatalogPanelWidth,
      child: PCard(
        child: _CitySheet(
          key: ValueKey('city-form-${c.slug}-$_revision'),
          api: widget.api,
          city: c,
          panel: true,
          draft: draft?.id == c.slug ? draft!.values : null,
          onDraft: (values) {
            _dirty = values != null;
            _drafts[widget.api] = values == null ? null : PanelDraft(c.slug, values);
            if (values != null) _selected = c.slug;
          },
          onSaved: () async {
            _dirty = false;
            _drafts[widget.api] = null;
            await _load();
            if (mounted) setState(() => _revision++);
          },
        ),
      ),
    );
  }

  Widget _listBody(Strings s, List<CityAdminRow> all, List<CityAdminRow> visible) {
    final context = _themed!;
    final z = ZV31.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('geo-scroll'),
        padding: EdgeInsets.zero,
        children: [
          KpiStrip(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            children: [
              zKpiTile(context, 'kpi-geo-total', s['geoTotal'], '${all.length}', Icons.place_outlined, z.primary),
              zKpiTile(context, 'kpi-geo-active', s['geoActiveKpi'], '${all.where((c) => c.active).length}', Icons.check_circle_outline, z.successFg),
              zKpiTile(context, 'kpi-geo-box', s['geoWithBox'], '${all.where((c) => c.hasBox).length}', Icons.crop_square_outlined, z.warningFg),
            ],
          ),
          Padding(padding: const EdgeInsets.all(ZSpace.md), child: _searchField(s)),
          if (visible.isEmpty)
            ZV31State.empty(key: const Key('geo-empty'), title: s['geoEmpty'])
          else
            for (final c in visible)
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, 8),
                child: PCard(
                  clip: true,
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    key: Key('geo-city-${c.slug}'),
                    onTap: AccessScope.can(context, Perm.catalogWrite) ? () => _showCity(s, c) : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: V31Cell(
                              c.name(s.lang),
                              strong: true,
                              sub: [
                                c.slug,
                                if (c.centerLat != null && c.centerLon != null) '${_coord(c.centerLat)}, ${_coord(c.centerLon)}',
                                if (!c.hasBox) s['geoNoBox'],
                              ].join(' · '),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: _status(c)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('geo-shown'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
        ],
      ),
    );
  }
}

class _CitySheet extends StatefulWidget {
  const _CitySheet({super.key, required this.api, required this.city, this.panel = false, this.draft, this.onDraft, this.onSaved});
  final CatalogApi api;
  final CityAdminRow city;

  /// The desktop side panel instead of the full page.
  final bool panel;
  final Map<String, Object>? draft;
  final ValueChanged<Map<String, Object>?>? onDraft;
  final VoidCallback? onSaved;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  static String _coord(double? v) => v == null ? '—' : v.toStringAsFixed(4);

  late final Map<String, String> _stored = {
    'ru': widget.city.nameRu,
    'kk': widget.city.nameKk,
    'en': widget.city.nameEn,
    'clat': widget.city.centerLat?.toString() ?? '',
    'clon': widget.city.centerLon?.toString() ?? '',
    'south': widget.city.south?.toString() ?? '',
    'west': widget.city.west?.toString() ?? '',
    'north': widget.city.north?.toString() ?? '',
    'east': widget.city.east?.toString() ?? '',
  };
  late final Map<String, TextEditingController> _fields = {
    for (final e in _stored.entries) e.key: TextEditingController(text: widget.draft?[e.key] as String? ?? e.value),
  };
  TextEditingController get _ru => _fields['ru']!;
  TextEditingController get _kk => _fields['kk']!;
  TextEditingController get _en => _fields['en']!;
  TextEditingController get _clat => _fields['clat']!;
  TextEditingController get _clon => _fields['clon']!;
  TextEditingController get _south => _fields['south']!;
  TextEditingController get _west => _fields['west']!;
  TextEditingController get _north => _fields['north']!;
  TextEditingController get _east => _fields['east']!;
  late bool _active = widget.draft?['active'] as bool? ?? widget.city.active;
  bool _busy = false;
  bool _error = false;

  void _changed() {
    setState(() {});
    final same = _active == widget.city.active && _fields.entries.every((e) => e.value.text == _stored[e.key]);
    widget.onDraft?.call(same ? null : {for (final e in _fields.entries) e.key: e.value.text, 'active': _active});
  }

  @override
  void dispose() {
    for (final c in [_ru, _kk, _en, _clat, _clon, _south, _west, _north, _east]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) {
    final raw = c.text.trim().replaceAll(',', '.');
    return raw.isEmpty ? null : double.tryParse(raw);
  }

  bool get _valid {
    if (_ru.text.trim().isEmpty || _kk.text.trim().isEmpty || _en.text.trim().isEmpty) return false;
    return _validCoordinates;
  }

  bool get _validCoordinates {
    for (final c in [_clat, _clon, _south, _north, _west, _east]) {
      if (c.text.trim().isEmpty) continue;
      final bound = c == _clat || c == _south || c == _north ? 90 : 180;
      final value = _num(c);
      if (value == null || !value.isFinite || value.abs() > bound) return false;
    }
    final box = [_num(_south), _num(_west), _num(_north), _num(_east)];
    final anyBox = box.any((v) => v != null);
    final allBox = box.every((v) => v != null);
    if (anyBox && !allBox) return false;
    if (allBox && (box[0]! >= box[2]! || box[1]! >= box[3]!)) return false;
    final clat = _num(_clat);
    final clon = _num(_clon);
    if ((clat == null) != (clon == null)) return false;
    if (allBox && clat != null && (clat < box[0]! || clat > box[2]! || clon! < box[1]! || clon > box[3]!)) return false;
    return true;
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await widget.api.saveCity(CityAdminRow(
        slug: widget.city.slug,
        nameRu: _ru.text,
        nameKk: _kk.text,
        nameEn: _en.text,
        active: _active,
        centerLat: _num(_clat),
        centerLon: _num(_clon),
        south: _num(_south),
        west: _num(_west),
        north: _num(_north),
        east: _num(_east),
      ));
      if (!mounted) return;
      if (widget.onSaved == null) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _busy = false);
        widget.onSaved!();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    }
  }

  Widget _field(Color ink, String key, TextEditingController c, String label) => V31Labelled(
    label,
    child: TextField(
      key: Key(key),
      controller: c,
      maxLength: 120,
      style: ZV31Text.bodyStrong.copyWith(color: ink),
      onChanged: (_) => _changed(),
      decoration: const InputDecoration(counterText: ''),
    ),
  );

  Widget _card(ZV31 z, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.md),
    child: PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _form);

  Widget _form(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final names = [
      _field(z.ink, 'geo-f-name-ru', _ru, catText(context, 'nameRu')),
      _field(z.ink, 'geo-f-name-kk', _kk, catText(context, 'nameKk')),
      _field(z.ink, 'geo-f-name-en', _en, catText(context, 'nameEn')),
    ];
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
    );
    final centreLat = _field(z.ink, 'geo-f-clat', _clat, catText(context, 'centreLat'));
    final centreLon = _field(z.ink, 'geo-f-clon', _clon, catText(context, 'centreLon'));
    final bounds = [
      pair(_field(z.ink, 'geo-f-south', _south, s['geoSouth']), _field(z.ink, 'geo-f-north', _north, s['geoNorth'])),
      pair(_field(z.ink, 'geo-f-west', _west, s['geoWest']), _field(z.ink, 'geo-f-east', _east, s['geoEast'])),
      Text(
        widget.city.hasBox ? '${s['geoBox']}: ${_coord(widget.city.south)} → ${_coord(widget.city.north)}, ${_coord(widget.city.west)} → ${_coord(widget.city.east)}' : s['geoNoBox'],
        key: const Key('geo-city-box'),
        style: ZV31Text.caption.copyWith(color: z.inkMuted),
      ),
      if (!_validCoordinates) Text(s['geoInvalidBox'], key: const Key('geo-invalid'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
    ];
    final status = V31Toggle(
      label: catText(context, 'cityOpen'),
      value: _active,
      switchKey: const Key('geo-f-active'),
      onChanged: (v) {
        _active = v;
        _changed();
      },
    );
    final error = _error ? Text(s['dirActionFailed'], key: const Key('geo-f-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)) : null;
    final save = FilledButton(
      key: const Key('geo-save'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
      onPressed: _valid && !_busy ? _save : null,
      child: Text(s['save']),
    );
    if (widget.panel) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.city.name(s.lang), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  const SizedBox(height: 12),
                  ...names,
                  centreLat,
                  centreLon,
                  status,
                  const SizedBox(height: 12),
                  ...bounds,
                  ?error,
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          save,
        ],
      );
    }
    final general = _card(z, widget.city.name(s.lang), names);
    final visibility = _card(z, catText(context, 'status'), [status]);
    final coords = _card(z, s['geoBox'], [pair(centreLat, centreLon), ...bounds]);
    final actions = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(child: OutlinedButton(key: const Key('geo-cancel'), style: outlineButton(context), onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s['cancel']))),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: save),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(key: const Key('geo-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop(false)),
                      Expanded(
                        child: Text('${s['geoEdit']} · ${widget.city.slug}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.title.copyWith(color: z.ink)),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.sm),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: Column(children: [general, coords])),
                        const SizedBox(width: ZSpace.md),
                        Expanded(flex: 2, child: visibility),
                      ],
                    )
                  else ...[general, visibility, coords],
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: error),
                  Align(alignment: Alignment.centerRight, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: actions)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
