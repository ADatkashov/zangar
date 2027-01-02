import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../geo/geo_api.dart';
import '../localization/loc.dart';
import '../catalog/catalog_v31.dart';
import '../finance_v31.dart' show V31Kpi, V31KpiRow;
import '../orders_pager.dart';
import '../wired/failure.dart';

/// Coverage of services by district (slot 101). Every number is computed by the server
/// (`GET /control/geo/coverage`); nothing is derived or invented here.
class GeoCoverageView extends StatefulWidget {
  const GeoCoverageView({super.key, required this.api, required this.cities});
  final GeoApi api;
  final List<CityAdminRow> cities;

  @override
  State<GeoCoverageView> createState() => _GeoCoverageViewState();
}

class _GeoCoverageViewState extends State<GeoCoverageView> {
  late String _city = widget.cities.first.slug;
  int _days = 30;
  String _query = '';
  bool? _covered;
  int _page = 0;
  int _size = 10;
  GeoCoverage? _data;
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
      final d = await widget.api.coverage(city: _city, days: _days, query: _query, covered: _covered, limit: _size, offset: _page * _size);
      if (!mounted || gen != _gen) return;
      setState(() {
        _data = d;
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

  static String _pct(double v) => '${v.toStringAsFixed(1)}%';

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
      return ZErrorState(key: const Key('gc-error'), title: l['gzLoadFailed'], message: failureText(l, _error!), retryLabel: l['retry'], onRetry: _load);
    }
    final d = data!;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: const Key('gc-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Text(l['gzCoverageTitle'], style: ZV31Text.title.copyWith(color: ZV31.of(context).ink)),
        const SizedBox(height: ZSpace.md),
        // City over the periods, then plain tiles two to a row (frame 9649:443643).
        V31Labelled(
          l['gzCity'],
          child: DropdownButtonFormField<String>(
            key: const Key('gc-city'),
            initialValue: _city,
            isExpanded: true,
            items: [
              for (final c in widget.cities)
                DropdownMenuItem(
                  value: c.slug,
                  child: Text(c.name(l.lang), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => v == null ? null : _refilter(() => _city = v),
          ),
        ),
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          children: [
            for (final n in [7, 30, 90]) V31Chip(key: Key('gc-days-$n'), label: l['gzDays$n'], selected: _days == n, onTap: () => _refilter(() => _days = n)),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        V31KpiRow(
          children: [
            V31Kpi(key: const Key('gc-kpi-districts'), label: l['gzKpiDistricts'], value: '${d.districts}'),
            V31Kpi(key: const Key('gc-kpi-services'), label: l['gzKpiServices'], value: '${d.services}'),
            V31Kpi(key: const Key('gc-kpi-avg'), label: l['gzKpiAvg'], value: _pct(d.averageCoveragePercent)),
            V31Kpi(key: const Key('gc-kpi-specialists'), label: l['gzKpiSpecialists'], value: '${d.specialists}'),
            V31Kpi(key: const Key('gc-kpi-companies'), label: l['gzKpiCompanies'], value: '${d.companies}'),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('gc-search'),
          decoration: InputDecoration(hintText: l['gzSearchDistrict'], prefixIcon: const Icon(Icons.search), isDense: true),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), () => _refilter(() => _query = v));
          },
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.xs,
          children: [
            ChoiceChip(
              key: const Key('gc-cov-all'),
              label: Text(l['gzCovAll']),
              selected: _covered == null,
              onSelected: (_) => _refilter(() => _covered = null),
            ),
            ChoiceChip(
              key: const Key('gc-cov-yes'),
              label: Text(l['gzCovCovered']),
              selected: _covered == true,
              onSelected: (_) => _refilter(() => _covered = true),
            ),
            ChoiceChip(
              key: const Key('gc-cov-no'),
              label: Text(l['gzCovUncovered']),
              selected: _covered == false,
              onSelected: (_) => _refilter(() => _covered = false),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        if (d.rows.isEmpty)
          SizedBox(
            height: 200,
            child: ZEmptyState(key: const Key('gc-empty'), title: l['gzCoverageEmpty']),
          )
        else
          for (final r in d.rows)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('gc-row-${r.districtId}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(r.nameRu, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        Text(_pct(r.coveragePercent), key: Key('gc-pct-${r.districtId}'), style: t.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: (r.coveragePercent / 100).clamp(0, 1), minHeight: 6, borderRadius: BorderRadius.circular(3)),
                    const SizedBox(height: 6),
                    Text(
                      [
                        '${l['gzThServices']}: ${r.services}',
                        '${l['gzThSpecialists']}: ${r.specialists}',
                        '${l['gzThCompanies']}: ${r.companies}',
                        '${l['gzThOrders']}: ${r.orders}',
                        if (r.partialOnly) l['gzPartialOnly'],
                        if (!r.active) l['gzDistrictOff'],
                      ].join(' · '),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ),
        OrdersPager(
          total: d.total,
          page: _page,
          size: _size,
          onPage: (p) {
            setState(() => _page = p);
            _load();
          },
          onSize: (n) => _refilter(() => _size = n),
        ),
        Text(
          l['gzCoverageNote'],
          key: const Key('gc-note'),
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
      ],
    );
  }
}
