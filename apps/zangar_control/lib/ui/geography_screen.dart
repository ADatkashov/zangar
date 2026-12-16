import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'access_denied_screen.dart';
import 'strings.dart';

/// Geography section (slot 097): the read-only admin city dictionary with geo
/// boxes. Editing city settings (098) and coverage zones (099) have no contract
/// and stay blocked in the matrix — this screen never mutates geo config.
class GeographyScreen extends StatefulWidget {
  const GeographyScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});
  final CatalogApi api;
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
        _error = e;
        _loading = false;
      });
    }
  }

  static String _coord(double? v) => v == null ? '—' : v.toStringAsFixed(4);

  Future<void> _showCity(Strings s, CityAdminRow c) async {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(c.name(s.lang)),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fact('slug', c.slug),
              fact(s['categoryRu'], c.nameRu),
              fact(s['categoryKk'], c.nameKk),
              fact(s['categoryEn'], c.nameEn),
              fact(s['catThStatus'], c.active ? s['mktActiveSt'] : s['mktInactiveSt']),
              if (c.centerLat != null && c.centerLon != null) fact(s['geoCenter'], '${_coord(c.centerLat)}, ${_coord(c.centerLon)}'),
              const SizedBox(height: ZSpace.xs),
              Text(
                c.hasBox ? '${s['geoBox']}: ${_coord(c.south)} → ${_coord(c.north)}, ${_coord(c.west)} → ${_coord(c.east)}' : s['geoNoBox'],
                key: const Key('geo-city-box'),
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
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
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['tabGeography'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['geoSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('geo-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && all == null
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

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e != null && e.toString().contains('403')) {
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

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 220,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Row(
              children: [
                _kpi('kpi-geo-total', s['geoTotal'], '${all.length}', Icons.place_outlined, const Color(0xFF7939E4)),
                _kpi('kpi-geo-active', s['geoActiveKpi'], '${all.where((c) => c.active).length}', Icons.check_circle_outline, const Color(0xFF2FA46E)),
                _kpi('kpi-geo-box', s['geoWithBox'], '${all.where((c) => c.hasBox).length}', Icons.crop_square_outlined, const Color(0xFFF59E0B)),
              ],
            ),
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
                  onTap: () => _showCity(s, c),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.location_city_outlined, size: 21, color: Color(0xFF7939E4)),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name(s.lang), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(
                              c.hasBox
                                  ? '${c.slug} · ${_coord(c.south)} → ${_coord(c.north)}'
                                  : '${c.slug} · ${s['geoNoBox']}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 1,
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
