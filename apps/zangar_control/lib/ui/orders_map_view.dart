import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/orders_api.dart';
import 'control_tabs.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';
import 'kpi_tiles.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Map groups of an active order (ref-063). Overdue follows the server's rule: the slot passed over two hours ago and
/// the work has not started.
const mapGroups = ['waiting', 'work', 'route', 'doing', 'overdue'];

const _groupColors = {
  'waiting': '#F59E0B',
  'work': '#7939E4',
  'route': '#2563EB',
  'doing': '#16A34A',
  'overdue': '#DC2626',
};

String mapGroup(ControlOrder o, DateTime now) {
  const beforeWork = {'pending', 'confirmed', 'assigned', 'accepted', 'en_route'};
  if (beforeWork.contains(o.status) && o.slot.isBefore(now.subtract(const Duration(hours: 2)))) return 'overdue';
  return switch (o.status) {
    'pending' || 'confirmed' => 'waiting',
    'en_route' => 'route',
    'arrived' || 'in_progress' => 'doing',
    _ => 'work',
  };
}

Color _color(String group) => Color(0xFF000000 | int.parse(_groupColors[group]!.substring(1), radix: 16));

/// Active-orders map (slot 047, ref-063): counters, a filter panel, the KUNDE map with a legend and the table of the
/// shown orders. Everything is derived from the fetched orders; routes, ETA and the client name are not in that data.
class OrdersMapView extends StatefulWidget {
  const OrdersMapView({super.key, required this.orders, required this.onOpen, this.cities = const {}, this.now});

  final List<ControlOrder> orders;
  final void Function(ControlOrder order) onOpen;

  /// slug -> city name; an unknown slug is shown as is.
  final Map<String, String> cities;
  final DateTime? now;

  @override
  State<OrdersMapView> createState() => _OrdersMapViewState();
}

class _OrdersMapViewState extends State<OrdersMapView> {
  final _groups = {...mapGroups};
  String? _city;
  String? _service;
  bool _todayOnly = false;

  DateTime get _now => widget.now ?? CityTime.now();

  String _cityName(ControlOrder o) => widget.cities[o.city] ?? o.city ?? '';

  String _location(ControlOrder o) => [_cityName(o), o.address].where((v) => v.isNotEmpty).join(', ');

  void _reset() => setState(() {
    _groups.addAll(mapGroups);
    _city = null;
    _service = null;
    _todayOnly = false;
  });

  List<ControlOrder> _scope() {
    final now = _now;
    return [
      for (final o in widget.orders)
        if (o.isOpen &&
            (_city == null || o.city == _city) &&
            (_service == null || o.serviceTitle == _service) &&
            (!_todayOnly || (o.slot.year == now.year && o.slot.month == now.month && o.slot.day == now.day)))
          o,
    ];
  }

  Future<void> _export(List<ControlOrder> rows) async {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    String cell(String v) {
      // A leading =, +, - or @ would run as a formula in a spreadsheet.
      final safe = v.startsWith(RegExp(r'[=+\-@]')) ? "'$v" : v;
      return '"${safe.replaceAll('"', '""')}"';
    }

    final csv = StringBuffer()
      ..writeln([s['ordersThNumber'], s['ordersThService'], s['ordersThCompany'], s['ordersThSpecialist'], s['ordersThStatus'], s['ordersThTime'], s['ordersThAddress']].map(cell).join(','));
    for (final o in rows) {
      csv.writeln([o.orderNumber, o.serviceTitle, o.partnerName, o.specialistName ?? '', orderStatusLabel(s, o.status), orderTimestamp(s, o.slot), _location(o)].map(cell).join(','));
    }
    await exportCsv(csv.toString(), filename: 'zangar-control-active-orders.csv');
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(w['mapExported'])));
  }

  Widget _tiles(List<ControlOrder> scope) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZangarColors.of(context);
    final now = _now;
    int count(String g) => scope.where((o) => mapGroup(o, now) == g).length;
    KpiTile tile(String key, String label, int value, IconData icon, Color tint) =>
        KpiTile(key: Key(key), label: label, value: '$value', icon: icon, tint: tint);
    return KpiGrid(
      tiles: [
        tile('map-kpi-active', s['ordKpiActive'], scope.length, Icons.shopping_cart_outlined, controlViolet),
        tile('map-kpi-work', w['mapGroup.work'], count('work'), Icons.play_circle_outline, controlViolet),
        tile('map-kpi-route', w['mapGroup.route'], count('route'), Icons.local_shipping_outlined, _color('route')),
        tile('map-kpi-doing', w['mapGroup.doing'], count('doing'), Icons.check, _color('doing')),
        tile('map-kpi-overdue', w['mapGroup.overdue'], count('overdue'), Icons.schedule, z.danger),
      ],
    );
  }

  Widget _drop(String key, String label, String? value, Map<String, String> values, ValueChanged<String?> onChanged) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: DropdownButtonFormField<String?>(
      key: ValueKey('$key-$value'),
      initialValue: value,
      isExpanded: true,
      isDense: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text(Strings.of(context)['ordFilterAll'])),
        for (final e in values.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: onChanged,
    ),
  );

  Widget _filters() {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final active = [for (final o in widget.orders) if (o.isOpen) o];
    final cities = {for (final o in active) if ((o.city ?? '').isNotEmpty) o.city!: _cityName(o)};
    final services = {for (final o in active) o.serviceTitle: o.serviceTitle};
    return ZCard(
      key: const Key('map-filters'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(w['mapFilters'], style: t.titleMedium)),
              TextButton(key: const Key('map-reset'), onPressed: _reset, child: Text(w['mapReset'])),
            ],
          ),
          _drop('map-city', s['ordFilterCity'], _city, cities, (v) => setState(() => _city = v)),
          const SizedBox(height: ZSpace.sm),
          Text(s['ordFilterStatus'], style: t.titleSmall),
          for (final g in mapGroups)
            CheckboxListTile(
              key: Key('map-group-$g'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(w['mapGroup.$g']),
              value: _groups.contains(g),
              onChanged: (v) => setState(() => v == true ? _groups.add(g) : _groups.remove(g)),
            ),
          _drop('map-service', s['ordFilterService'], _service, services, (v) => setState(() => _service = v)),
          SwitchListTile(
            key: const Key('map-today'),
            contentPadding: EdgeInsets.zero,
            title: Text(w['mapTodayOnly']),
            value: _todayOnly,
            onChanged: (v) => setState(() => _todayOnly = v),
          ),
        ],
      ),
    );
  }

  Widget _map(List<ControlOrder> points, double height) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    if (points.isEmpty) {
      return SizedBox(height: height, child: ZEmptyState(key: const Key('ord-map-empty'), title: s['ordMapNoPoints']));
    }
    final now = _now;
    final center = GeoPoint(
      points.fold<double>(0, (sum, o) => sum + o.latitude!) / points.length,
      points.fold<double>(0, (sum, o) => sum + o.longitude!) / points.length,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            key: const Key('ord-map-view'),
            height: height,
            // A new key on a changed selection: the markers are set once, when the map is ready.
            child: KundeMapView(
              key: ValueKey('ord-map-${points.map((o) => '${o.id}${o.status}').join()}'),
              config: MapsConfig.fromEnvironment(language: s.lang),
              initialCenter: center,
              initialZoom: 12,
              dark: Theme.of(context).brightness == Brightness.dark,
              onReady: (controller) => controller.markers.setAll([
                for (final o in points)
                  MapMarker(id: o.id, point: GeoPoint(o.latitude!, o.longitude!), color: _groupColors[mapGroup(o, now)]!),
              ]),
            ),
          ),
        ),
        const SizedBox(height: ZSpace.xs),
        Wrap(
          key: const Key('map-legend'),
          spacing: ZSpace.md,
          runSpacing: ZSpace.xs,
          children: [
            for (final g in mapGroups)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 10, color: _color(g)),
                  const SizedBox(width: 4),
                  Text(w['mapGroup.$g'], style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Widget _status(Strings s, ControlOrder o) => mapGroup(o, _now) == 'overdue'
      ? ZStatusBadge(kind: ZStatusKind.danger, label: WireStrings.of(context)['mapGroup.overdue'])
      : ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status));

  /// Opens the order's point in an external map; a row without a point gets an empty slot, not a dead button.
  Widget _navigate(ControlOrder o) {
    final to = MapDestination.tryParse(o.latitude, o.longitude);
    if (to == null) return const SizedBox(width: ZSpace.minTarget);
    return SizedBox(
      width: ZSpace.minTarget,
      child: IconButton(
        key: Key('ord-map-open-${o.id}'),
        tooltip: MapStrings.of(context)['showOnMap'],
        onPressed: () => openInMaps(context, action: MapAction.show, destination: to, address: o.address),
        icon: const Icon(Icons.map_outlined, size: 20),
      ),
    );
  }

  Widget _table(List<ControlOrder> rows, bool wide) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget cell(String text, int flex, {TextStyle? style}) =>
        Expanded(flex: flex, child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? t.bodyMedium));
    return ZCard(
      key: const Key('map-table'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(w.count('mapTableTitle', rows.length), key: const Key('ord-map-title'), style: t.titleMedium)),
              IconButton(key: const Key('map-export'), tooltip: w['mapExport'], onPressed: rows.isEmpty ? null : () => _export(rows), icon: const Icon(Icons.download_outlined)),
            ],
          ),
          if (wide) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
              child: Row(
                children: [
                  for (final (label, flex) in [
                    (s['ordersThNumber'], 12),
                    (s['ordersThService'], 20),
                    (s['ordersThCompany'], 16),
                    (s['ordersThSpecialist'], 16),
                    (s['ordersThStatus'], 18),
                    (s['ordersThTime'], 16),
                    (s['ordersThAddress'], 26),
                  ])
                    cell(label, flex, style: t.bodySmall?.copyWith(color: z.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(width: ZSpace.minTarget),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          for (final o in rows)
            InkWell(
              key: Key('ord-map-item-${o.id}'),
              onTap: () => widget.onOpen(o),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: wide
                    ? Row(
                        children: [
                          cell(o.orderNumber.isEmpty ? '—' : o.orderNumber, 12, style: t.bodyMedium?.copyWith(color: controlViolet, fontWeight: FontWeight.w700)),
                          cell(o.serviceTitle, 20),
                          cell(o.partnerName, 16),
                          cell(o.specialistName ?? '—', 16),
                          Expanded(flex: 18, child: Align(alignment: Alignment.centerLeft, child: _status(s, o))),
                          cell(orderTimestamp(s, o.slot), 16),
                          cell(_location(o), 26),
                          _navigate(o),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(o.orderNumber.isEmpty ? o.serviceTitle : '${o.orderNumber} · ${o.serviceTitle}', style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text(_location(o), style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Flexible(child: _status(s, o)),
                          _navigate(o),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final scope = _scope();
    final rows = [for (final o in scope) if (_groups.contains(mapGroup(o, now))) o];
    final points = [for (final o in rows) if (o.hasMapPoint) o];
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 1000 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_map(points, wide ? 420 : 300), const SizedBox(height: ZSpace.md), _table(rows, wide)],
        );
        return ListView(
          key: const Key('ord-map-scroll'),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xl),
          children: [
            _tiles(scope),
            const SizedBox(height: ZSpace.md),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 260, child: _filters()),
                  const SizedBox(width: ZSpace.md),
                  Expanded(child: body),
                ],
              )
            else ...[
              ExpansionTile(
                key: const Key('map-filters-toggle'),
                title: Text(WireStrings.of(context)['mapFilters']),
                tilePadding: EdgeInsets.zero,
                children: [_filters()],
              ),
              body,
            ],
          ],
        );
      },
    );
  }
}
