part of 'orders_paged_view.dart';

/// The headers of the order list: the wide toolbar, the phone problem queue over the shared search field.
extension _OrdersHead on _OrdersPagedViewState {
  Widget? _updated(BuildContext context) {
    final at = _updatedAt;
    if (at == null || !ShellTitle.above(context)) return null;
    String two(int v) => v.toString().padLeft(2, '0');
    return Text(
      WireStrings.of(context).count('ordUpdated', '${two(at.hour)}:${two(at.minute)}'),
      key: const Key('orders-updated'),
      style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
    );
  }

  List<Widget> _phoneHead(BuildContext context, Strings s, WireStrings w) => [
    if (!ShellTitle.above(context)) OrdersHeader(onRefresh: () => _load(reload: true), updatedAt: _updatedAt),
    ProblemPhoneBar(
      filters: _filters,
      onChanged: (next) {
        if (next.query.isEmpty) {
          _debounce?.cancel();
          _search.clear();
        }
        _apply(next);
      },
      total: _data?.total,
      cities: _cities,
      services: _services,
      searchOpen: _searchOpen,
      onSearch: () {
        _update(() => _searchOpen = !_searchOpen);
        // A closed field must not keep filtering the queue unseen.
        if (!_searchOpen && _search.text.isNotEmpty) {
          _debounce?.cancel();
          _search.clear();
          _apply(_filters.copyWith(query: ''));
        }
      },
      mapView: _mapView,
      onView: (map) => _update(() => _mapView = map),
    ),
    if (_searchOpen && !_mapView)
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: _searchField(w, filtersButton: false)),
    if (_opening) const LinearProgressIndicator(minHeight: 2),
  ];

  /// Header, search, tabs and (when opened) counters and filters. The map view has its own filter panel.
  List<Widget> _head(BuildContext context, Strings s, WireStrings w, double width) {
    final wide = width >= 880;
    final shellTitle = ShellTitle.above(context);
    final chips = OrdersServerFilterBar(filters: _filters, onChanged: _apply, cities: _cities, services: _services);
    return [
      if (!shellTitle) OrdersHeader(onRefresh: () => _load(reload: true), updatedAt: _updatedAt),
      OrdersToolbar(
        search: _mapView ? null : _searchField(w),
        mapView: _mapView,
        onView: (map) => _update(() => _mapView = map),
        filtersOpen: _filtersOpen,
        onFilters: () => _update(() => _filtersOpen = !_filtersOpen),
        filtered: _filters.city != null || _filters.offerId != null || _filters.range != null,
        // Wide screens show the filters in the row; the narrow toolbar keeps the button inside the search field.
        wideFilters: false,
        toggleInSearch: true,
        chips: wide && !_mapView ? chips : null,
        // The phone frame (127:246322) has no list / map switch.
        switchable: width >= 600 || _mapView,
      ),
      if (!_mapView) ...[
        if (!widget.problemsOnly)
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 0, wide ? 24 : 16, 4),
            child: OrdersMonitorTabs(
              data: _data,
              selected: _selectedSegment,
              filtered: _filters.active,
              phone: width < 600,
              onSelect: _segment,
            ),
          ),
        if (_filtersOpen && !wide) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: chips),
      ],
      if (_opening) const LinearProgressIndicator(minHeight: 2),
    ];
  }
}
