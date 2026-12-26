import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../geo/geo_api.dart';
import '../../shell/unsaved_guard.dart';
import '../admins/admin_parts.dart' show inlineButton;
import '../localization/loc.dart';
import '../orders_pager.dart';
import '../wired/failure.dart';
import 'zone_editor_screen.dart';
import 'zone_scheme.dart';
import '../control_palette.dart';

const _fallbackColor = controlViolet;

/// Service zones of one city (slot 099): server-paged list with status counts and search, a schematic outline drawing
/// and the create/edit entry points (slot 100). Everything shown comes from `GET /control/geo/zones`.
class GeoZonesView extends StatefulWidget {
  const GeoZonesView({
    super.key,
    required this.api,
    required this.catalog,
    required this.cities,
    required this.canEdit,
  });
  final GeoApi api;
  final CatalogApi catalog;
  final List<CityAdminRow> cities;
  final bool canEdit;

  @override
  State<GeoZonesView> createState() => _GeoZonesViewState();
}

class _GeoZonesViewState extends State<GeoZonesView> {
  late String _city = widget.cities.first.slug;
  String _status = 'all';
  String _query = '';
  int _page = 0;
  int _size = 10;
  GeoZonePage? _data;
  Object? _error;
  bool _loading = true;
  int _gen = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.api.zones(
        city: _city,
        status: _status == 'all' ? null : _status,
        query: _query,
        limit: _size,
        offset: _page * _size,
      );
      if (!mounted || gen != _gen) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _refilter(VoidCallback change) {
    setState(() {
      change();
      _page = 0;
    });
    _load();
  }

  Future<void> _open(GeoZone? zone) async {
    final dirty = ValueNotifier<bool>(false);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => UnsavedChangesGuard(
          isDirty: () => dirty.value,
          child: Scaffold(
            body: SafeArea(
              child: ZoneEditorScreen(
                api: widget.api,
                catalog: widget.catalog,
                cities: widget.cities,
                city: zone?.city ?? _city,
                zone: zone,
                editable: widget.canEdit,
                dirty: dirty,
              ),
            ),
          ),
        ),
      ),
    );
    dirty.dispose();
    if (saved == true && mounted) _load();
  }

  Widget _chip(String key, String label, int? count, String value) => Padding(
    padding: const EdgeInsets.only(right: ZSpace.xs),
    child: ChoiceChip(
      key: Key(key),
      label: Text(count == null ? label : '$label $count'),
      selected: _status == value,
      onSelected: (_) => _refilter(() => _status = value),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final data = _data;
    if (_loading && data == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 64),
            ),
        ],
      );
    }
    if (_error != null && data == null) {
      return ZErrorState(
        key: const Key('gz-error'),
        title: l['gzLoadFailed'],
        message: failureText(l, _error!),
        retryLabel: l['retry'],
        onRetry: _load,
      );
    }
    final page = data!;
    final list = _list(context, l, page);
    final scheme = _scheme(context, l, page);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 900;
        return ListView(
          key: const Key('gz-scroll'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: list),
                  const SizedBox(width: ZSpace.md),
                  Expanded(flex: 3, child: scheme),
                ],
              )
            else ...[
              list,
              const SizedBox(height: ZSpace.md),
              scheme,
            ],
          ],
        );
      },
    );
  }

  Widget _list(BuildContext context, Loc l, GeoZonePage page) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final cityNames = {for (final c in widget.cities) c.slug: c.name(l.lang)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('gz-city'),
                initialValue: _city,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l['gzCity'],
                  isDense: true,
                ),
                items: [
                  for (final c in widget.cities)
                    DropdownMenuItem(
                      value: c.slug,
                      child: Text(
                        c.name(l.lang),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => v == null ? null : _refilter(() => _city = v),
              ),
            ),
            if (widget.canEdit) ...[
              const SizedBox(width: ZSpace.sm),
              FilledButton.icon(
                key: const Key('gz-create'),
                style: inlineButton,
                onPressed: () => _open(null),
                icon: const Icon(Icons.add),
                label: Text(l['gzCreateZone']),
              ),
            ],
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('gz-search'),
          decoration: InputDecoration(
            hintText: l['gzSearchZone'],
            prefixIcon: const Icon(Icons.search),
            isDense: true,
          ),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(
              const Duration(milliseconds: 300),
              () => _refilter(() => _query = v),
            );
          },
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          runSpacing: ZSpace.xs,
          children: [
            _chip('gz-st-all', l['gzAll'], page.active + page.inactive, 'all'),
            _chip('gz-st-active', l['gzActive'], page.active, 'active'),
            _chip('gz-st-inactive', l['gzInactive'], page.inactive, 'inactive'),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        if (page.items.isEmpty)
          SizedBox(
            height: 200,
            child: ZEmptyState(
              key: const Key('gz-empty'),
              title: _status == 'all' && _query.isEmpty
                  ? l['gzZonesEmpty']
                  : l['gzZonesFiltered'],
            ),
          )
        else
          for (final zone in page.items)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('gz-zone-${zone.id}'),
                onTap: () => _open(zone),
                child: Row(
                  children: [
                    Container(
                      key: Key('gz-swatch-${zone.id}'),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: (parseZoneColor(zone.color) ?? _fallbackColor)
                            .withValues(alpha: 0.3),
                        border: Border.all(
                          color: parseZoneColor(zone.color) ?? _fallbackColor,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            zone.name,
                            style: t.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${cityNames[zone.city] ?? zone.city} · ${zone.areaKm2.toStringAsFixed(1)} ${l['gzKm2']} · ${l['gzDistricts']}: ${zone.districts.length}',
                            style: t.bodySmall?.copyWith(color: z.muted),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.xs),
                    Flexible(
                      child: ZStatusBadge(
                        kind: zone.active
                            ? ZStatusKind.success
                            : ZStatusKind.neutral,
                        label: zone.active
                            ? l['gzStActive']
                            : l['gzStInactive'],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        OrdersPager(
          total: page.total,
          page: _page,
          size: _size,
          onPage: (p) {
            setState(() => _page = p);
            _load();
          },
          onSize: (n) => _refilter(() => _size = n),
        ),
      ],
    );
  }

  Widget _scheme(BuildContext context, Loc l, GeoZonePage page) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final drawn = [
      for (final zone in page.items)
        (
          polygon: zone.polygon,
          color: parseZoneColor(zone.color) ?? _fallbackColor,
          active: zone.active,
          selected: false,
        ),
    ];
    return ZCard(
      key: const Key('gz-scheme'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l['gzSchemeTitle'],
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.sm),
          if (drawn.isEmpty)
            SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  l['gzSchemeEmpty'],
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              ),
            )
          else
            ZoneScheme(zones: drawn, label: l['gzSchemeTitle']),
          const SizedBox(height: ZSpace.sm),
          Text(
            l['gzSchemeNote'],
            key: const Key('gz-scheme-note'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
  }
}
