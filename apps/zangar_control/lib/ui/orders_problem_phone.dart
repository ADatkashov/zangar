import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_page_api.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'orders_pager.dart';
import 'orders_rows_views.dart';
import 'orders_server_filters.dart';
import 'phone_queue.dart';
import 'review_v31_parts.dart' show v31Age;
import 'strings.dart';

// The problem order queue on a phone, Figma 127:251964: filter chips over flat queue rows.

/// «Все · N», «Город», «Период» as the frame has them; the service filter and the search and map switches the frame
/// does not draw are in the sheet behind the last chip.
class ProblemPhoneBar extends StatelessWidget {
  const ProblemPhoneBar({
    super.key,
    required this.filters,
    required this.onChanged,
    required this.total,
    required this.cities,
    required this.services,
    required this.searchOpen,
    required this.onSearch,
    required this.mapView,
    required this.onView,
  });

  final OrderServerFilters filters;
  final ValueChanged<OrderServerFilters> onChanged;

  /// The server's count of the queue; null while it is being read.
  final int? total;

  /// slug -> name
  final Map<String, String> cities;

  /// offer id -> title
  final Map<String, String> services;
  final bool searchOpen;
  final VoidCallback onSearch;
  final bool mapView;
  final ValueChanged<bool> onView;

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

  Widget _menu(String key, String label, Map<String, String> values, String? value, ValueChanged<String?> pick, String all) =>
      MenuAnchor(
        menuChildren: [
          MenuItemButton(onPressed: () => pick(null), child: Text(all)),
          for (final e in values.entries)
            MenuItemButton(
              onPressed: () => pick(e.key),
              trailingIcon: e.key == value ? const Icon(Icons.check, size: 18) : null,
              child: Text(e.value),
            ),
        ],
        builder: (context, menu, _) => FittedBox(
          fit: BoxFit.scaleDown,
          child: OrderChip31(
            key: Key(key),
            label: values[value] ?? label,
            selected: values[value] != null,
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
          ),
        ),
      );

  /// The service filter and the search and map switches, which the frame does not draw.
  Future<void> _more(BuildContext context) => showQueueSheet(context, (sheet, _) {
    final s = Strings.of(context);
    void leave(VoidCallback act) {
      Navigator.pop(sheet);
      act();
    }

    return [
      if (services.isNotEmpty)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _menu('filter-service', s['ordFilterService'], services, filters.offerId,
              (v) => leave(() => onChanged(filters.copyWith(offerId: v))), s['ordFilterAll']),
        ),
      ListTile(
        key: const Key('problems-search-toggle'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.search),
        title: Text(WireStrings.of(context)['ordSearchHint']),
        selected: searchOpen,
        onTap: () => leave(onSearch),
      ),
      ListTile(
        key: const Key('ord-view-map'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.map_outlined),
        title: Text(s['ordViewMap']),
        onTap: () => leave(() => onView(true)),
      ),
    ];
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final range = filters.range;
    final narrowed = filters.city != null || filters.offerId != null || range != null || filters.query.isNotEmpty;
    return QueueChips(
      end: [
        if (mapView)
          IconButton(
            key: const Key('ord-view-list'),
            tooltip: s['ordViewList'],
            onPressed: () => onView(false),
            icon: Icon(Icons.view_list_outlined, color: z.inkMuted),
          )
        else
          QueueMoreChip(active: searchOpen || filters.offerId != null, onTap: () => _more(context)),
      ],
      children: [
        if (!mapView) ...[
          OrderChip31(
            key: const Key('problems-all'),
            label: orderV31Text(context, 'all'),
            count: narrowed ? null : total,
            selected: !narrowed,
            onTap: () => onChanged(const OrderServerFilters(problem: true)),
          ),
          if (cities.isNotEmpty)
            _menu('filter-city', s['ordFilterCity'], cities, filters.city,
                (v) => onChanged(filters.copyWith(city: v)), s['ordFilterAll']),
          OrderChip31(
            key: const Key('filter-period'),
            label: range == null ? w['ordPeriod'] : '${wireDate(range.start)} – ${wireDate(range.end)}',
            selected: range != null,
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
      ],
    );
  }
}

/// Flat `V3/QueueItem` rows. The pager, which the frame does not draw, follows the last row only when the queue is
/// longer than one page of the smallest size.
class ProblemPhoneList extends StatelessWidget {
  const ProblemPhoneList({
    super.key,
    required this.data,
    required this.page,
    required this.size,
    required this.onOpen,
    required this.onPage,
    required this.onSize,
    this.note,
  });

  final OrderRowsPage data;
  final int page;
  final int size;
  final void Function(OrderRowDto row) onOpen;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onSize;

  /// When the list was read.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (data.items.isEmpty) {
      return LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: bounds.maxHeight),
            child: ZStateView(
              key: const Key('orders-empty'),
              icon: Icons.inbox_outlined,
              title: s['ordersEmptyTitle'],
              message: s['ordersEmptyBody'],
            ),
          ),
        ),
      );
    }
    return ListView(
      key: const Key('orders-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        for (final o in data.items) _ProblemRow(row: o, onTap: () => onOpen(o)),
        if (data.total > orderPageSizes.first) _pager(context),
        if (note case final note?) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: note),
      ],
    );
  }

  Widget _pager(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final pages = orderPageCount(data.total, size);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            key: const Key('orders-prev'),
            tooltip: s['ordPrevPage'],
            onPressed: page > 0 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text('${s['ordPage']} ${page + 1} / $pages', key: const Key('orders-page'), style: muted),
                DropdownButton<int>(
                  key: const Key('orders-page-size'),
                  value: size,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  style: muted,
                  items: [for (final n in orderPageSizes) DropdownMenuItem(value: n, child: Text('$n'))],
                  onChanged: (v) => v == null ? null : onSize(v),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('orders-next'),
            tooltip: s['ordNextPage'],
            onPressed: page + 1 < pages ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.row, required this.onTap});
  final OrderRowDto row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final now = CityTime.now();
    final overdueBy = now.difference(row.slot);
    // Only an overdue visit has a server time to count from; an open dispute carries none, so it shows no age.
    final age = row.problemReason == 'overdue' && !overdueBy.isNegative
        ? v31Age(context, DateTime.now().subtract(overdueBy))
        : null;
    return Semantics(
      button: true,
      child: Material(
        color: z.surface,
        child: InkWell(
        key: Key('order-${row.id}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: z.divider))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              // The age tag's height even without one, so that the rows of the queue are equal.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      '${(row.orderNumber ?? '').isEmpty ? '' : '№${row.orderNumber} · '}${row.partnerName}',
                      style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
                    ),
                  ),
                  if (age != null) ZV31StatusTag(age, key: Key('order-age-${row.id}'), tone: ZV31Tone.warning),
                ],
              )),
              Text(
                row.problemReason == null
                    ? orderStatusLabel(s, row.status)
                    : w.wire('ordProblemReason', row.problemReason!),
                style: ZV31Text.bodyStrong.copyWith(color: z.ink),
              ),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      '${orderClientLabel(w, row)} · ${orderV31Text(context, 'visitAt').replaceFirst('{x}', _visit(context, now))}',
                      key: Key('order-client-${row.id}'),
                      style: muted,
                    ),
                  ),
                  Text(row.priceLabel, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  /// The time alone for a visit today, «вчера» for yesterday, otherwise the date and the time.
  String _visit(BuildContext context, DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    final t = row.slot;
    final time = '${two(t.hour)}:${two(t.minute)}';
    final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
    if (days == 0) return time;
    if (days == 1) return orderV31Text(context, 'yesterday');
    return '${two(t.day)}.${two(t.month)} $time';
  }
}
