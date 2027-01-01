import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/orders_api.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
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

/// Active-orders map (Figma 127:248411): filter chips, the KUNDE map with a legend that counts each group and the
/// list of the shown orders. Everything is derived from the fetched orders; routes, ETA and the client name are not in that data.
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

  Widget _filters(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final now = _now;
    final active = [
      for (final o in widget.orders)
        if (o.isOpen) o,
    ];
    final cities = {
      for (final o in active)
        if ((o.city ?? '').isNotEmpty) o.city!: _cityName(o),
    };
    final services = {for (final o in active) o.serviceTitle: o.serviceTitle};
    final scope = _scope();
    return Wrap(
      key: const Key('map-filters'),
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OrderMenuChip31(
          fieldKey: 'map-city',
          label: s['ordFilterCity'],
          allLabel: s['ordFilterAll'],
          value: _city,
          values: cities,
          onChanged: (v) => setState(() => _city = v),
        ),
        OrderMenuChip31(
          fieldKey: 'map-service',
          label: s['ordFilterService'],
          allLabel: s['ordFilterAll'],
          value: _service,
          values: services,
          onChanged: (v) => setState(() => _service = v),
        ),
        MenuAnchor(
          menuChildren: [
            for (final g in mapGroups)
              CheckboxMenuButton(
                key: Key('map-group-$g'),
                closeOnActivate: false,
                value: _groups.contains(g),
                onChanged: (v) => setState(() => v == true ? _groups.add(g) : _groups.remove(g)),
                child: Text('${w['mapGroup.$g']} · ${scope.where((o) => mapGroup(o, now) == g).length}'),
              ),
          ],
          builder: (context, menu, _) => OrderChip31(
            key: const Key('map-status'),
            label: s['ordFilterStatus'],
            selected: _groups.length != mapGroups.length,
            chevron: true,
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
          ),
        ),
        OrderChip31(
          key: const Key('map-today'),
          label: w['mapTodayOnly'],
          selected: _todayOnly,
          onTap: () => setState(() => _todayOnly = !_todayOnly),
        ),
        TextButton(key: const Key('map-reset'), onPressed: _reset, child: Text(w['mapReset'])),
      ],
    );
  }

  Widget _map(BuildContext context, List<ControlOrder> scope, List<ControlOrder> points, double height) {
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
                  Text(
                    '${w['mapGroup.$g']} · ${scope.where((o) => mapGroup(o, now) == g).length}',
                    style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  /// Opens the order's point in an external map; a row without a point gets no button.
  Widget _navigate(BuildContext context, ControlOrder o) {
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

  Widget _row(BuildContext context, ControlOrder o) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final status = mapGroup(o, _now) == 'overdue'
        ? WireStrings.of(context)['mapGroup.overdue']
        : orderStatusLabel(s, o.status);
    return InkWell(
      key: Key('ord-map-item-${o.id}'),
      onTap: () => widget.onOpen(o),
      borderRadius: BorderRadius.circular(z.radiusControl),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
              child: ZV31Icon(ZV31Glyph.mapPin, size: 20, color: z.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.orderNumber.isEmpty ? o.serviceTitle : '№${o.orderNumber} · ${o.serviceTitle}',
                    style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                  ),
                  Text('${_location(o)} · $status', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
            _navigate(context, o),
            ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ],
        ),
      ),
    );
  }

  /// The orders beside the map; the ones without a point stay listed, below the ones drawn.
  Widget _list(BuildContext context, List<ControlOrder> rows, List<ControlOrder> points) {
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final without = [
      for (final o in rows)
        if (!o.hasMapPoint) o,
    ];
    return OrderCard31(
      key: const Key('map-table'),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                orderV31Text(context, 'onMap', points.length),
                key: const Key('ord-map-title'),
                style: ZV31Text.bodyStrong.copyWith(color: z.ink),
              ),
            ),
            IconButton(
              key: const Key('map-export'),
              tooltip: w['mapExport'],
              onPressed: rows.isEmpty ? null : () => _export(rows),
              icon: const Icon(Icons.download_outlined),
            ),
          ],
        ),
        for (final o in points) _row(context, o),
        if (without.isNotEmpty) ...[
          Divider(color: z.divider),
          Text(orderV31Text(context, 'noPoint', without.length), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          for (final o in without) _row(context, o),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _page);

  Widget _page(BuildContext context) {
    final now = _now;
    final scope = _scope();
    final rows = [
      for (final o in scope)
        if (_groups.contains(mapGroup(o, now))) o,
    ];
    final points = [
      for (final o in rows)
        if (o.hasMapPoint) o,
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 1000 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        final height = wide && bounds.hasBoundedHeight ? (bounds.maxHeight - 150).clamp(360.0, 720.0) : 300.0;
        final map = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(orderV31Text(context, 'activeMap'), style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink)),
            _map(context, scope, points, height),
          ],
        );
        final side = wide ? 24.0 : 16.0;
        return ListView(
          key: const Key('ord-map-scroll'),
          padding: EdgeInsets.fromLTRB(side, 4, side, 24),
          children: [
            _filters(context),
            const SizedBox(height: 8),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Expanded(child: map),
                  SizedBox(width: 340, child: _list(context, rows, points)),
                ],
              )
            else
              // One child, so the rows under the map are built with it.
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [map, _list(context, rows, points)],
              ),
          ],
        );
      },
    );
  }
}
