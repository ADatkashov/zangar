import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Client-side filters over the loaded list (the control list endpoint has no city/service query parameters).
class OrderFilters {
  const OrderFilters({this.city, this.service, this.status});
  final String? city;
  final String? service;
  final String? status;

  OrderFilters copyWith({
    Object? city = _keep,
    Object? service = _keep,
    Object? status = _keep,
  }) => OrderFilters(
    city: identical(city, _keep) ? this.city : city as String?,
    service: identical(service, _keep) ? this.service : service as String?,
    status: identical(status, _keep) ? this.status : status as String?,
  );

  bool matches(ControlOrder o) =>
      (city == null || o.city == city) &&
      (service == null || o.serviceTitle == service) &&
      (status == null || o.status == status);

  static const _keep = Object();
}

List<String> distinctOrderValues(
  List<ControlOrder> all,
  String? Function(ControlOrder) pick,
) => ({
  for (final o in all)
    if (pick(o) case final v? when v.isNotEmpty) v,
}.toList()..sort());

/// Three dropdown filters (city / service / status) in one scrollable row.
class OrdersFilterBar extends StatelessWidget {
  const OrdersFilterBar({
    super.key,
    required this.orders,
    required this.filters,
    required this.onChanged,
  });

  final List<ControlOrder> orders;
  final OrderFilters filters;
  final ValueChanged<OrderFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
      child: Row(
        children: [
          OrdersDropdown(
            fieldKey: 'filter-city',
            label: s['ordFilterCity'],
            allLabel: s['ordFilterAll'],
            value: filters.city,
            values: {
              for (final v in distinctOrderValues(orders, (o) => o.city)) v: v,
            },
            onChanged: (v) => onChanged(filters.copyWith(city: v)),
          ),
          OrdersDropdown(
            fieldKey: 'filter-service',
            label: s['ordFilterService'],
            allLabel: s['ordFilterAll'],
            value: filters.service,
            values: {
              for (final v in distinctOrderValues(
                orders,
                (o) => o.serviceTitle,
              ))
                v: v,
            },
            onChanged: (v) => onChanged(filters.copyWith(service: v)),
          ),
          OrdersDropdown(
            fieldKey: 'filter-status',
            label: s['ordFilterStatus'],
            allLabel: s['ordFilterAll'],
            value: filters.status,
            values: {
              for (final v in distinctOrderValues(orders, (o) => o.status))
                v: orderStatusLabel(s, v),
            },
            onChanged: (v) => onChanged(filters.copyWith(status: v)),
          ),
        ],
      ),
    );
  }
}

/// One labelled dropdown of the order filter row ("all" plus the given values).
class OrdersDropdown extends StatelessWidget {
  const OrdersDropdown({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String fieldKey;
  final String label;
  final String allLabel;
  final String? value;
  final Map<String, String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: SizedBox(
        width: 200,
        child: Semantics(
          label: label,
          child: DropdownButtonFormField<String?>(
            key: Key(fieldKey),
            initialValue: value,
            isExpanded: true,
            isDense: true,
            decoration: InputDecoration(labelText: label, isDense: true),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(allLabel, overflow: TextOverflow.ellipsis),
              ),
              for (final e in values.entries)
                DropdownMenuItem<String?>(
                  value: e.key,
                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}
