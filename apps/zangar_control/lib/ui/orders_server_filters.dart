import 'package:material_ui/material_ui.dart';

import 'localization/wire_strings.dart';
import 'order_v31.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Order statuses the server accepts as one `status` value.
const orderStatuses = [
  'pending',
  'confirmed',
  'declined',
  'cancelled',
  'assigned',
  'accepted',
  'en_route',
  'arrived',
  'in_progress',
  'completed',
];

/// Filters of the server-paged order list; every field maps to a query parameter of `GET /control/orders`.
class OrderServerFilters {
  const OrderServerFilters({
    this.status,
    this.city,
    this.offerId,
    this.range,
    this.problem = false,
    this.query = '',
    this.group,
  });

  final String? status;

  /// Offer city slug.
  final String? city;
  final String? offerId;

  /// Creation-time range (whole days, the end day included).
  final DateTimeRange? range;
  final bool problem;
  final String query;

  /// Status group of a monitoring tab (new, assigned, in_work, cancelled).
  final String? group;

  DateTime? get from => range == null ? null : DateTime(range!.start.year, range!.start.month, range!.start.day);

  /// Exclusive upper bound: the start of the day after the last selected day.
  DateTime? get to => range == null ? null : DateTime(range!.end.year, range!.end.month, range!.end.day + 1);

  bool get active =>
      status != null ||
      city != null ||
      offerId != null ||
      range != null ||
      problem ||
      group != null ||
      query.isNotEmpty;

  OrderServerFilters copyWith({
    Object? status = _keep,
    Object? city = _keep,
    Object? offerId = _keep,
    Object? range = _keep,
    bool? problem,
    String? query,
    Object? group = _keep,
  }) => OrderServerFilters(
    group: identical(group, _keep) ? this.group : group as String?,
    status: identical(status, _keep) ? this.status : status as String?,
    city: identical(city, _keep) ? this.city : city as String?,
    offerId: identical(offerId, _keep) ? this.offerId : offerId as String?,
    range: identical(range, _keep) ? this.range : range as DateTimeRange?,
    problem: problem ?? this.problem,
    query: query ?? this.query,
  );

  static const _keep = Object();
}

/// Status, city, service and period filter chips of the paged order list. City and service are offered only when the
/// catalog loaded.
class OrdersServerFilterBar extends StatelessWidget {
  const OrdersServerFilterBar({
    super.key,
    required this.filters,
    required this.onChanged,
    this.cities = const {},
    this.services = const {},
  });

  final OrderServerFilters filters;
  final ValueChanged<OrderServerFilters> onChanged;

  /// slug -> name
  final Map<String, String> cities;

  /// offer id -> title
  final Map<String, String> services;

  Future<void> _pickRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: filters.range,
    );
    if (picked != null) onChanged(filters.copyWith(range: picked));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final range = filters.range;
    return Wrap(
      spacing: 8,
      children: [
        if (cities.isNotEmpty)
          OrderMenuChip31(
            fieldKey: 'filter-city',
            label: s['ordFilterCity'],
            allLabel: s['ordFilterAll'],
            value: filters.city,
            values: cities,
            onChanged: (v) => onChanged(filters.copyWith(city: v)),
          ),
        if (services.isNotEmpty)
          OrderMenuChip31(
            fieldKey: 'filter-service',
            label: s['ordFilterService'],
            allLabel: s['ordFilterAll'],
            value: filters.offerId,
            values: services,
            onChanged: (v) => onChanged(filters.copyWith(offerId: v)),
          ),
        OrderMenuChip31(
          fieldKey: 'filter-status',
          label: s['ordFilterStatus'],
          allLabel: s['ordFilterAll'],
          value: filters.status,
          values: {for (final v in orderStatuses) v: orderStatusLabel(s, v)},
          onChanged: (v) => onChanged(filters.copyWith(status: v, group: null)),
        ),
        OrderChip31(
          key: const Key('filter-period'),
          label: range == null ? w['ordPeriod'] : '${wireDate(range.start)} – ${wireDate(range.end)}',
          selected: range != null,
          chevron: true,
          onTap: () => _pickRange(context),
        ),
        if (range != null)
          IconButton(
            key: const Key('filter-period-clear'),
            tooltip: w['ordPeriodClear'],
            onPressed: () => onChanged(filters.copyWith(range: null)),
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}
