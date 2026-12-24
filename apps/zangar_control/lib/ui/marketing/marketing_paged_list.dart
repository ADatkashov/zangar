import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import '../orders_pager.dart';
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
  });
  final String keyPrefix;
  final MktFetch<T> fetch;
  final Widget Function(BuildContext context, T row) rowBuilder;
  final String statusPrefix;
  final String? note;

  /// Extra filter controls under the search field; the owner changes [refreshKey] to re-run the query.
  final Widget? filters;
  final Object? refreshKey;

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
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final p = widget.keyPrefix;
    final d = _data;
    if (_loading && d == null) {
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
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: Key('$p-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        if (d.summary != null) ...[
          d.summary!,
          const SizedBox(height: ZSpace.sm),
        ],
        TextField(
          key: Key('$p-search'),
          decoration: InputDecoration(
            hintText: l['mcSearch'],
            prefixIcon: const Icon(Icons.search),
            isDense: true,
          ),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(
              const Duration(milliseconds: 300),
              () => _refilter(() => _query = v),
            );
          },
        ),
        const SizedBox(height: ZSpace.sm),
        if (widget.filters != null) ...[
          widget.filters!,
          const SizedBox(height: ZSpace.xs),
        ],
        Wrap(
          runSpacing: ZSpace.xs,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: ZSpace.xs),
              child: ChoiceChip(
                key: Key('$p-st-all'),
                label: Text(l['mcAllStatuses']),
                selected: _status.isEmpty,
                onSelected: (_) => _refilter(() => _status = ''),
              ),
            ),
            for (final e in page.counts.entries)
              Padding(
                padding: const EdgeInsets.only(right: ZSpace.xs),
                child: ChoiceChip(
                  key: Key('$p-st-${e.key}'),
                  label: Text(
                    '${codeLabel(l, widget.statusPrefix, e.key)} ${e.value}',
                  ),
                  selected: _status == e.key,
                  onSelected: (_) => _refilter(() => _status = e.key),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        if (page.items.isEmpty)
          SizedBox(
            height: 200,
            child: ZEmptyState(key: Key('$p-empty'), title: l['mcEmpty']),
          )
        else
          for (final row in page.items)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: widget.rowBuilder(context, row),
            ),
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
        if (widget.note != null)
          Text(
            widget.note!,
            key: Key('$p-note'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
      ],
    );
  }
}
