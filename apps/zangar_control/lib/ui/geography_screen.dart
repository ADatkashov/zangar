import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/unsaved_guard.dart';
import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../geo/geo_api.dart';
import 'catalog/catalog_v31.dart';
import 'geo/city_sheet.dart';
import 'geo/city_views.dart';
import 'people_v31.dart';
import 'geo/geo_coverage_view.dart';
import 'geo/geo_zones_view.dart';
import 'localization/loc.dart';
import 'wired/derive.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'strings.dart';

/// Geography section (frame 127:246827): the city dictionary with the selected city beside it. A city's stored box is
/// not drawn by the frame; saving keeps it as it is. The frame's "add city" needs a server create the API lacks.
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
  int _tab = 0; // 0 cities, 1 zones, 2 coverage
  late final GeoApi? _geo = widget.geo ?? deriveGeo(widget.api);

  /// The city in the desktop panel; null is the first of the list.
  String? _selected;

  /// Bumped after a save, so the panel takes the reloaded values.
  int _revision = 0;
  bool _dirty = false;

  /// The panel holds a new city.
  bool _adding = false;
  static final _drafts = Expando<PanelDraft>();

  /// A context below the V3.1 theme, for the builders of this state.
  BuildContext? _themed;

  @override
  void initState() {
    super.initState();
    final draft = _drafts[widget.api];
    if (draft != null) {
      _adding = draft.id.isEmpty;
      _selected = _adding ? null : draft.id;
      _dirty = true;
    }
    _load();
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

  Future<void> _showCity(Strings s, CityAdminRow c) async {
    // A full page inside the shell (reference: «Настройки города»), not a sheet.
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => UnsavedChangesGuard(
          child: CitySheet(api: widget.api, city: c),
        ),
      ),
    );
    if (saved == true && mounted) _load();
  }

  /// Shows the city [slug] in the panel, or the form of a new one for an empty [slug].
  Future<void> _selectCity(String slug) async {
    if (_adding ? slug.isEmpty : slug == _selected) return;
    if (_dirty && await confirmDiscard(context) != true) return;
    if (!mounted) return;
    _drafts[widget.api] = null;
    setState(() {
      _dirty = false;
      _adding = slug.isEmpty;
      if (!_adding) _selected = slug;
    });
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    AccessScope.maybeOf(context); // zone editing follows the operator's permissions once they arrive
    final all = _items;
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
              ? _tableBody(s, all ?? const [])
              : _listBody(s, all ?? const []);
          if (framed) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tabs != null || _canAdd(all)) ...[_toolbar(tabs, all), const SizedBox(height: 12)],
                  Expanded(child: body),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The phone frames (9615:422243, 9649:442352, 9649:443643) have no description under the title.
              if (!isCompactWidth(context) && _tab != 1) SectionHeader(title: s['tabGeography'], subtitle: s['geoSubtitle']),
              if (tabs != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                  child: tabs,
                ),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  bool _canAdd(List<CityAdminRow>? all) => _tab == 0 && all != null && widget.api is CityCreateApi && AccessScope.can(_themed!, Perm.catalogWrite);

  Widget _toolbar(Widget? tabs, List<CityAdminRow>? all) => Row(
    children: [
      Expanded(child: tabs ?? const SizedBox.shrink()),
      if (_canAdd(all))
        FilledButton.icon(
          key: const Key('geo-add'),
          style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
          onPressed: () => _selectCity(''),
          icon: const Icon(Icons.add),
          label: Text(catText(_themed!, 'addCity')),
        ),
    ],
  );

  Widget _geoTab(Strings s, List<CityAdminRow>? all) {
    if (all == null) return _loading ? const Center(child: CircularProgressIndicator()) : _errorBody(s);
    final cities = [
      for (final c in all)
        if (c.active) c,
    ];
    if (cities.isEmpty) {
      return SingleChildScrollView(
        child: ZV31State.empty(key: const Key('geo-no-cities'), title: Loc.of(context)['gzNoCities']),
      );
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

  Widget _tableBody(Strings s, List<CityAdminRow> all) {
    final selected = _adding ? null : all.where((c) => c.slug == _selected).firstOrNull ?? all.firstOrNull;
    return CityTableView(
      onRefresh: _load,
      cities: all,
      selected: selected,
      panel: _adding
          ? _cityPanel(s, const CityAdminRow(slug: '', nameRu: '', nameKk: '', nameEn: '', active: false), true)
          : selected == null
          ? null
          : _cityPanel(s, selected, AccessScope.can(_themed!, Perm.catalogWrite)),
      onSelect: (c) => _selectCity(c.slug),
    );
  }

  Widget _cityPanel(Strings s, CityAdminRow c, bool editable) {
    if (!editable) return CityFactsPanel(city: c);
    final draft = _drafts[widget.api];
    return SizedBox(
      key: const Key('geo-panel'),
      width: kCatalogPanelWidth,
      child: PCard(
        child: CitySheet(
          key: ValueKey('city-form-${c.slug}-$_revision'),
          api: widget.api,
          city: c,
          panel: true,
          draft: draft?.id == c.slug ? draft!.values : null,
          onDraft: (values) {
            _dirty = values != null;
            _drafts[widget.api] = values == null ? null : PanelDraft(c.slug, values);
            if (values != null && c.slug.isNotEmpty) _selected = c.slug;
          },
          onSaved: (slug) async {
            _adding = false;
            _selected = slug;
            _dirty = false;
            _drafts[widget.api] = null;
            await _load();
            if (mounted) setState(() => _revision++);
          },
        ),
      ),
    );
  }

  Widget _listBody(Strings s, List<CityAdminRow> all) =>
      CityCardsView(cities: all, onRefresh: _load, onOpen: AccessScope.can(_themed!, Perm.catalogWrite) ? (c) => _showCity(s, c) : null);
}
