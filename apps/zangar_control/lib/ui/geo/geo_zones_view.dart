import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../geo/geo_api.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/loc.dart';
import '../orders_pager.dart';
import '../wired/failure.dart';
import 'zone_editor_screen.dart';
import '../catalog/catalog_v31.dart';
import '../people_v31.dart';

/// Service zones of one city (frame 9649:442352): server-paged list with status counts and search and the create/edit
/// entry points (slot 100). Everything shown comes from `GET /control/geo/zones`.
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
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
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

  Widget _chip(String key, String label, int count, String value) =>
      V31Chip(key: Key(key), label: '$label $count', selected: _status == value, onTap: () => _refilter(() => _status = value));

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
    return ListView(
      key: const Key('gz-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [_list(context, l, data!)],
    );
  }

  Widget _list(BuildContext context, Loc l, GeoZonePage page) {
    final z = ZV31.of(context);
    final cityNames = {for (final c in widget.cities) c.slug: c.name(l.lang)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Labelled(
          l['gzCity'],
          child: DropdownButtonFormField<String>(
            key: const Key('gz-city'),
            initialValue: _city,
            isExpanded: true,
            items: [
              for (final c in widget.cities)
                DropdownMenuItem(value: c.slug, child: Text(c.name(l.lang), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => v == null ? null : _refilter(() => _city = v),
          ),
        ),
        if (widget.canEdit) ...[
          FilledButton.icon(
            key: const Key('gz-create'),
            onPressed: () => _open(null),
            icon: const Icon(Icons.add),
            label: Text(l['gzCreateZone']),
          ),
          const SizedBox(height: ZSpace.sm),
        ],
        PSearch(
          key: const Key('gz-search'),
          controller: _search,
          hint: l['gzSearchZone'],
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), () => _refilter(() => _query = v));
          },
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.xs,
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
              title: _status == 'all' && _query.isEmpty ? l['gzZonesEmpty'] : l['gzZonesFiltered'],
            ),
          )
        else
          for (final zone in page.items)
            InkWell(
              key: Key('gz-zone-${zone.id}'),
              onTap: () => _open(zone),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(zone.name, style: ZV31Text.bodyStrong.copyWith(color: z.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(
                            '${cityNames[zone.city] ?? zone.city} · ${zone.areaKm2.toStringAsFixed(1)} ${l['gzKm2']} · ${l['gzDistricts']}: ${zone.districts.length}',
                            style: ZV31Text.caption.copyWith(color: z.inkMuted),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.xs),
                    Text(zone.active ? l['gzStActive'] : l['gzStInactive'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    const SizedBox(width: ZSpace.xs),
                    ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
                  ],
                ),
              ),
            ),
        if (page.total > _size)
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
}
