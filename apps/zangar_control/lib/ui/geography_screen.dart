import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/unsaved_guard.dart';
import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../geo/geo_api.dart';
import 'admins/admin_parts.dart' show TopTab;
import 'geo/geo_coverage_view.dart';
import 'geo/geo_zones_view.dart';
import 'localization/loc.dart';
import 'wired/derive.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'strings.dart';
import 'control_palette.dart';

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

  @override
  void initState() {
    super.initState();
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    AccessScope.maybeOf(context); // zone editing follows the operator's permissions once they arrive
    final all = _items;
    final q = _query.trim().toLowerCase();
    final visible = [
      for (final c in all ?? const <CityAdminRow>[])
        if (q.isEmpty || '${c.nameRu} ${c.nameKk} ${c.nameEn} ${c.slug}'.toLowerCase().contains(q)) c,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: s['tabGeography'],
            subtitle: s['geoSubtitle'],
            actions: [
              IconButton(
                key: const Key('geo-refresh'),
                tooltip: s['refresh'],
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_geo != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
              child: Row(children: [
                for (final (i, k) in ['gzTabCities', 'gzTabZones', 'gzTabCoverage'].indexed)
                  KeyedSubtree(key: Key('geo-tab-$i'), child: TopTab(label: Loc.of(context)[k], selected: _tab == i, onTap: () => setState(() => _tab = i))),
              ]),
            ),
          Expanded(
            child: _tab > 0 && _geo != null
                ? _geoTab(s, all)
                : _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 64)),
                    ],
                  )
                : (_error != null && all == null)
                ? _errorBody(s)
                : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  Widget _geoTab(Strings s, List<CityAdminRow>? all) {
    if (all == null) return _loading ? const Center(child: CircularProgressIndicator()) : _errorBody(s);
    final cities = [for (final c in all) if (c.active) c];
    if (cities.isEmpty) return ZEmptyState(key: const Key('geo-no-cities'), title: Loc.of(context)['gzNoCities']);
    return _tab == 1
        ? GeoZonesView(key: const Key('geo-zones'), api: _geo!, catalog: widget.api, cities: cities, canEdit: ControlAccess.canEditCatalog(widget.access))
        : GeoCoverageView(key: const Key('geo-coverage'), api: _geo!, cities: cities);
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('geo-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _listBody(Strings s, List<CityAdminRow> all, List<CityAdminRow> visible) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('geo-scroll'),
        padding: EdgeInsets.zero,
        children: [
          KpiStrip(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            children: [
              zKpiTile(context, 'kpi-geo-total', s['geoTotal'], '${all.length}', Icons.place_outlined, controlViolet),
              zKpiTile(context, 'kpi-geo-active', s['geoActiveKpi'], '${all.where((c) => c.active).length}', Icons.check_circle_outline, controlGreen),
              zKpiTile(context, 'kpi-geo-box', s['geoWithBox'], '${all.where((c) => c.hasBox).length}', Icons.crop_square_outlined, controlAmber),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: TextField(
              key: const Key('geo-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(hintText: s['geoSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
            ),
          ),
          if (visible.isEmpty)
            SizedBox(
              height: 320,
              child: ZEmptyState(key: const Key('geo-empty'), title: s['geoEmpty']),
            )
          else
            for (final c in visible)
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                child: ZCard(
                  key: Key('geo-city-${c.slug}'),
                  onTap: AccessScope.can(context, Perm.catalogWrite) ? () => _showCity(s, c) : null,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: controlViolet.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.location_city_outlined, size: 21, color: controlViolet),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name(s.lang), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(
                              [
                                c.slug,
                                if (c.centerLat != null && c.centerLon != null) '${_coord(c.centerLat)}, ${_coord(c.centerLon)}',
                                if (!c.hasBox) s['geoNoBox'],
                              ].join(' · '),
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: ZStatusBadge(
                          kind: c.active ? ZStatusKind.success : ZStatusKind.neutral,
                          label: c.active ? s['mktActiveSt'] : s['mktInactiveSt'],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('geo-shown'), style: t.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.api, required this.city});
  final CatalogApi api;
  final CityAdminRow city;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  static String _coord(double? v) => v == null ? '—' : v.toStringAsFixed(4);

  late final _ru = TextEditingController(text: widget.city.nameRu);
  late final _kk = TextEditingController(text: widget.city.nameKk);
  late final _en = TextEditingController(text: widget.city.nameEn);
  late final _clat = TextEditingController(text: widget.city.centerLat?.toString() ?? '');
  late final _clon = TextEditingController(text: widget.city.centerLon?.toString() ?? '');
  late final _south = TextEditingController(text: widget.city.south?.toString() ?? '');
  late final _west = TextEditingController(text: widget.city.west?.toString() ?? '');
  late final _north = TextEditingController(text: widget.city.north?.toString() ?? '');
  late final _east = TextEditingController(text: widget.city.east?.toString() ?? '');
  late bool _active = widget.city.active;
  bool _busy = false;
  bool _error = false;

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
      if (mounted) Navigator.of(context).pop(true);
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

  Widget _field(String key, TextEditingController c, String label, {bool counter = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: TextField(
        key: Key(key),
        controller: c,
        maxLength: 120,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, isDense: true, counterText: counter ? null : ''),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.md),
        child: ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.sm),
              ...children,
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final general = _card(widget.city.name(s.lang), [
      _field('geo-f-name-ru', _ru, s['categoryRu']),
      _field('geo-f-name-kk', _kk, s['categoryKk']),
      _field('geo-f-name-en', _en, s['categoryEn']),
    ]);
    final status = _card(s['mktActiveSt'], [
      SwitchListTile(
        key: const Key('geo-f-active'),
        contentPadding: EdgeInsets.zero,
        title: Text(s['mktActiveSt']),
        value: _active,
        onChanged: (v) => setState(() => _active = v),
      ),
    ]);
    final coords = _card(s['geoBox'], [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _field('geo-f-clat', _clat, s['geoCenterLat'], counter: false)),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: _field('geo-f-clon', _clon, s['geoCenterLon'], counter: false)),
      ]),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _field('geo-f-south', _south, s['geoSouth'], counter: false)),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: _field('geo-f-north', _north, s['geoNorth'], counter: false)),
      ]),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _field('geo-f-west', _west, s['geoWest'], counter: false)),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: _field('geo-f-east', _east, s['geoEast'], counter: false)),
      ]),
      Text(
        widget.city.hasBox ? '${s['geoBox']}: ${_coord(widget.city.south)} → ${_coord(widget.city.north)}, ${_coord(widget.city.west)} → ${_coord(widget.city.east)}' : s['geoNoBox'],
        key: const Key('geo-city-box'),
        style: t.bodySmall?.copyWith(color: z.muted),
      ),
      if (!_validCoordinates) Text(s['geoInvalidBox'], key: const Key('geo-invalid'), style: TextStyle(color: z.danger)),
    ]);
    final actions = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(child: OutlinedButton(key: const Key('geo-cancel'), onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s['cancel']))),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: FilledButton(key: const Key('geo-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save']))),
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
                      child: Text('${s['geoEdit']} · ${widget.city.slug}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontSize: wide ? 28 : null, fontWeight: FontWeight.w800)),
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
                      Expanded(flex: 2, child: Column(children: [status])),
                    ],
                  )
                else ...[general, status, coords],
                if (_error) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(s['dirActionFailed'], key: const Key('geo-f-error'), style: TextStyle(color: z.danger))),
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
