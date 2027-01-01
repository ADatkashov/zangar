import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import '../orders_pager.dart';
import '../v31_tabs.dart' show v31PhoneWidth;
import '../wired/failure.dart';
import 'marketing_format.dart';

typedef MktFetch<T> = Future<({MktPage<T> page, Widget? summary})> Function(
  String status,
  String query,
  int offset,
  int limit,
);

/// Server-paged list with status chips built from the server's own counts, search and pager. Used by promo codes,
/// campaigns and mailings (slots 085, 082, 087).
class MarketingPagedList<T> extends StatefulWidget {
  const MarketingPagedList({
    super.key,
    required this.keyPrefix,
    required this.fetch,
    required this.rowBuilder,
    required this.statusPrefix,
    this.note,
    this.filters,
    this.refreshKey,
    this.actions = const [],
    this.table,
    this.tableWidth = 900,
    this.side,
    this.noteOnTop = false,
    this.searchHint,
  });
  final String keyPrefix;
  final MktFetch<T> fetch;
  final Widget Function(BuildContext context, T row) rowBuilder;
  final String statusPrefix;
  final String? note;

  /// Extra filter controls under the search field; the owner changes [refreshKey] to re-run the query.
  final Widget? filters;
  final Object? refreshKey;

  /// Section actions in the top row of the list.
  final List<Widget> actions;

  /// Draws the rows as a table from [tableWidth]; below it each row is a card of [rowBuilder].
  final Widget Function(BuildContext context, List<T> rows, bool withSide)? table;
  final double tableWidth;

  /// The panel of the chosen row beside the table, on a screen wide enough for both.
  final Widget Function(BuildContext context, List<T> rows)? side;
  final bool noteOnTop;
  final String? searchHint;

  /// Width from which [side] stands beside the table.
  static const sideWidth = 1120.0;

  @override
  State<MarketingPagedList<T>> createState() => _MarketingPagedListState<T>();
}

class _MarketingPagedListState<T> extends State<MarketingPagedList<T>> {
  ({MktPage<T> page, Widget? summary})? _data;
  Object? _error;
  bool _loading = true;
  String _status = '';
  String _query = '';
  int _page = 0;
  int _size = 10;
  int _gen = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MarketingPagedList<T> old) {
    super.didUpdateWidget(old);
    if (old.refreshKey != widget.refreshKey) {
      _page = 0;
      _load();
    }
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
      final d = await widget.fetch(_status, _query, _page * _size, _size);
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

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _content(context, box.maxWidth));

  Widget _content(BuildContext context, double width) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final p = widget.keyPrefix;
    final d = _data;
    final pad = width < v31PhoneWidth ? 16.0 : 24.0;
    if (_loading && d == null) {
      return ListView(
        padding: EdgeInsets.all(pad),
        children: [ZV31Skeleton(label: l['mcSearch'], hero: false, rows: 5)],
      );
    }
    if (_error != null && d == null) {
      return ZErrorState(
        key: Key('$p-error'),
        title: l['mcLoadFailed'],
        message: failureText(l, _error!),
        retryLabel: l['retry'],
        onRetry: _load,
      );
    }
    final page = d!.page;
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final note = widget.note == null ? null : Text(widget.note!, key: Key('$p-note'), style: muted);
    final asTable = widget.table != null && width >= widget.tableWidth && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final side = asTable && widget.side != null && width >= MarketingPagedList.sideWidth && page.items.isNotEmpty;
    final search = ZV31Search(
      key: Key('$p-search'),
      hint: widget.searchHint ?? l['mcSearch'],
      clearLabel: l['searchClear'],
      onChanged: (v) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 300), () => _refilter(() => _query = v));
      },
    );
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        search,
        const SizedBox(height: 8),
        if (widget.filters != null) widget.filters!,
        Wrap(
          spacing: 8,
          children: [
            ZV31Chip(
              key: Key('$p-st-all'),
              label: l['mcAllStatuses'],
              selected: _status.isEmpty,
              onTap: () => _refilter(() => _status = ''),
            ),
            for (final e in page.counts.entries)
              ZV31Chip(
                key: Key('$p-st-${e.key}'),
                label: codeLabel(l, widget.statusPrefix, e.key),
                count: e.value,
                selected: _status == e.key,
                onTap: () => _refilter(() => _status = e.key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (page.items.isEmpty)
          SizedBox(
            height: 200,
            child: ZEmptyState(key: Key('$p-empty'), title: l['mcEmpty']),
          )
        else if (asTable)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: widget.table!(context, page.items, side))
        else
          for (final row in page.items) widget.rowBuilder(context, row),
        OrdersPager(
          total: page.total,
          page: _page,
          size: _size,
          onPage: (n) {
            setState(() => _page = n);
            _load();
          },
          onSize: (n) => _refilter(() => _size = n),
        ),
        if (note != null && !widget.noteOnTop) note,
      ],
    );
    return ListView(
      key: Key('$p-scroll'),
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 16),
      children: [
        if (widget.actions.isNotEmpty || (note != null && widget.noteOnTop))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: widget.noteOnTop && note != null ? note : const SizedBox.shrink()),
                ...widget.actions,
              ],
            ),
          ),
        if (d.summary != null) ...[d.summary!, const SizedBox(height: 12)],
        if (side)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: list),
              const SizedBox(width: 16),
              SizedBox(width: 340, child: widget.side!(context, page.items)),
            ],
          )
        else
          list,
      ],
    );
  }
}
