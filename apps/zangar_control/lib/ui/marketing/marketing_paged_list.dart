import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart' show ControlApiException;
import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import '../orders_pager.dart';
import '../phone_queue.dart' show showQueueSheet;
import '../strings.dart';
import '../v31_tabs.dart' show v31PhoneWidth;
import '../wired/failure.dart';
import 'marketing_format.dart';
import 'phone/phone_list.dart';
import 'phone/phone_parts.dart';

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
    this.phone,
    this.bare = false,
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

  /// Replaces the table and cards on a phone.
  final MktPhoneList<T>? phone;

  /// Rows only, for frames that draw no search, status chips or totals; the pager appears when the rows do not fit.
  final bool bare;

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
  final _input = TextEditingController();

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
    _input.dispose();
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

  Future<void> _refilter(VoidCallback change) {
    setState(() {
      change();
      _page = 0;
    });
    return _load();
  }

  static (String, String) _failure(Loc l, Object error) =>
      error is ControlApiException && error.code == 'feature_disabled'
      ? (l['mcOff'], l['mcOffHint'])
      : (l['mcLoadFailed'], failureText(l, error));

  Widget _search(Loc l) => ZV31Search(
    key: Key('${widget.keyPrefix}-search'),
    controller: _input,
    hint: widget.searchHint ?? l['mcSearch'],
    clearLabel: l['searchClear'],
    onChanged: (v) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () => _refilter(() => _query = v));
    },
  );

  Widget _statusChips(Loc l, MktPage<T> page, [VoidCallback? rebuild]) {
    Future<void> pick(String status) async {
      final done = _refilter(() => _status = status);
      rebuild?.call();
      await done;
      rebuild?.call();
    }

    return Wrap(
      spacing: 8,
      children: [
        ZV31Chip(
          key: Key('${widget.keyPrefix}-st-all'),
          label: l['mcAllStatuses'],
          selected: _status.isEmpty,
          onTap: () => pick(''),
        ),
        for (final e in page.counts.entries)
          ZV31Chip(
            key: Key('${widget.keyPrefix}-st-${e.key}'),
            label: codeLabel(l, widget.statusPrefix, e.key),
            count: e.value,
            selected: _status == e.key,
            onTap: () => pick(e.key),
          ),
      ],
    );
  }

  Widget _pager(int total) => OrdersPager(
    total: total,
    page: _page,
    size: _size,
    onPage: (n) {
      setState(() => _page = n);
      _load();
    },
    onSize: (n) => _refilter(() => _size = n),
  );

  /// Search, filters, totals and the note, which the phone frames have no place for.
  Future<void> _sheet(Loc l) => showQueueSheet(
    context,
    (sheet, rebuild) => [
      _search(l),
      ...?widget.phone!.filters?.call(rebuild),
      _statusChips(l, _data!.page, rebuild),
      if (_data!.summary != null) ...[const SizedBox(height: 8), _data!.summary!],
      if (widget.note != null) ...[const SizedBox(height: 8), PhoneNote(widget.note!, key: Key('${widget.keyPrefix}-note'))],
      const SizedBox(height: 8),
      PhoneButton(Strings.of(context)['refresh'], buttonKey: const Key('mkt-refresh'), primary: false, onPressed: () => _load().then((_) => rebuild())),
    ],
  );

  Widget _phone(BuildContext context, MktPhoneList<T> phone) {
    final l = Loc.of(context);
    final p = widget.keyPrefix;
    final page = _data!.page;
    final filtered = _status.isNotEmpty || _query.isNotEmpty || phone.filtered;
    final empty = page.items.isEmpty;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: Key('$p-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (widget.bare ? !empty && phone.createButton != null : !empty || filtered)
            PhoneListHead(
              create: empty ? null : phone.createButton,
              moreKey: Key('$p-more'),
              active: filtered,
              onMore: widget.bare ? null : () => _sheet(l),
            ),
          if (empty)
            PhoneState(key: Key('$p-empty'), title: l['mcEmpty'], action: phone.createButton)
          else
            for (final row in page.items) phone.row(context, row),
          if (page.total > _size || _page > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _pager(page.total)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _content(context, box.maxWidth));

  Widget _content(BuildContext context, double width) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final p = widget.keyPrefix;
    final d = _data;
    final pad = width < v31PhoneWidth ? 16.0 : 24.0;
    final phone = width < v31PhoneWidth ? widget.phone : null;
    if (_loading && d == null) {
      return ListView(
        padding: EdgeInsets.all(pad),
        children: [ZV31Skeleton(label: l['mcSearch'], hero: false, rows: 5)],
      );
    }
    if (_error != null && d == null) {
      // The server answers 404 `feature_disabled` for a part whose flag is off: that is not a failed load.
      final (title, message) = _failure(l, _error!);
      if (phone != null) {
        return SingleChildScrollView(
          child: PhoneState(
            key: Key('$p-error'),
            title: title,
            message: message,
            action: PhoneButton(l['retry'], onPressed: _load),
          ),
        );
      }
      return ZErrorState(
        key: Key('$p-error'),
        title: title,
        message: message,
        retryLabel: l['retry'],
        onRetry: _load,
      );
    }
    if (phone != null) return _phone(context, phone);
    final page = d!.page;
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final note = widget.note == null ? null : Text(widget.note!, key: Key('$p-note'), style: muted);
    final asTable = widget.table != null && width >= widget.tableWidth && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final side = asTable && widget.side != null && width >= MarketingPagedList.sideWidth && page.items.isNotEmpty;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.bare) ...[
          _search(l),
          const SizedBox(height: 8),
          if (widget.filters != null) widget.filters!,
          _statusChips(l, page),
          const SizedBox(height: 8),
        ],
        if (page.items.isEmpty)
          SizedBox(
            height: 200,
            child: ZEmptyState(key: Key('$p-empty'), title: l['mcEmpty']),
          )
        else if (asTable)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: widget.table!(context, page.items, side))
        else
          for (final row in page.items) widget.rowBuilder(context, row),
        if (!widget.bare || page.total > _size || _page > 0) _pager(page.total),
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
