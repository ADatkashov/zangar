import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/admin_errors.dart';
import '../disputes/models.dart';
import '../realtime/live.dart';
import 'localization/admin_strings.dart';
import 'table/table_kit.dart';

typedef PageFetch<T> = Future<({int total, List<T> items})> Function(int offset, int limit);

/// A failed load: localized reason + Retry. A 403 can carry its own text (e.g. addresses: "no permission").
class LoadFailure extends StatelessWidget {
  const LoadFailure({super.key, required this.error, required this.onRetry, this.forbidden});
  final Object error;
  final VoidCallback onRetry;

  /// Replaces the generic 403 message (title, body).
  final (String, String)? forbidden;

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    final denied = error is ControlApiException && (error as ControlApiException).forbidden;
    if (denied && forbidden != null) {
      return ZStateView(
        key: const Key('load-forbidden'),
        icon: Icons.lock_outline,
        title: forbidden!.$1,
        message: forbidden!.$2,
      );
    }
    return ZStateView(
      key: const Key('load-error'),
      icon: denied ? Icons.lock_outline : Icons.error_outline,
      title: s[adminErrorKey(error)],
      actionLabel: denied ? null : s['adRetry'],
      onAction: denied ? null : onRetry,
    );
  }
}

/// Server-paged list with the four states (loading, error + Retry, empty, data) and a previous/next pager. A new
/// [version] reloads the current page; a new [fetch] identity must come with a new widget key (filters change).
class PagedView<T> extends StatefulWidget {
  const PagedView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyText,
    this.pageSize = 20,
    this.version = 0,
    this.forbidden,
    this.header,
    this.bodyBuilder,
    this.card = false,
    this.sizes = const [],
    this.topics = const {},
  });

  /// Live signals that read the current page again; empty: only the operator reloads.
  final Set<String> topics;
  final PageFetch<T> fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyText;
  final int pageSize;
  final int version;
  final (String, String)? forbidden;
  final Widget? header;

  /// Header (filters), rows and pager inside one card (ref 129).
  final bool card;

  /// Page sizes offered in the footer; empty hides the choice.
  final List<int> sizes;

  /// Lays the page out (table header + rows on wide screens); default is the items in a column.
  final Widget Function(BuildContext context, List<T> items)? bodyBuilder;

  @override
  State<PagedView<T>> createState() => _PagedViewState<T>();
}

class _PagedViewState<T> extends State<PagedView<T>> {
  List<T>? _items;
  int _total = 0;
  int _page = 0;
  Object? _error;
  int _generation = 0;
  late int _size = widget.pageSize;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PagedView<T> old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final r = await widget.fetch(_page * _size, _size);
      if (!mounted || generation != _generation) return;
      if (r.items.isEmpty && _page > 0) {
        _page = 0;
        await _load();
        return;
      }
      setState(() {
        _items = r.items;
        _total = r.total;
      });
    } on Object catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = e);
    }
  }

  /// The same page again, without skeletons; a failed read keeps what is shown.
  Future<void> _reloadSilently() async {
    if (_items == null && _error == null) return;
    final generation = _generation;
    final page = _page;
    await silently(() => widget.fetch(page * _size, _size), (r) {
      if (!mounted || generation != _generation) return;
      if (r.items.isEmpty && page > 0) {
        _page = 0;
        unawaited(_load());
        return;
      }
      setState(() {
        _items = r.items;
        _total = r.total;
        _error = null;
      });
    });
  }

  void _go(int page) {
    _page = page;
    _load();
  }

  @override
  Widget build(BuildContext context) => widget.topics.isEmpty
      ? _content(context)
      : RealtimeRefresh(topics: widget.topics, onRefresh: _reloadSilently, child: _content(context));

  Widget _content(BuildContext context) {
    final items = _items;
    if (_error != null) {
      return LoadFailure(error: _error!, onRetry: _load, forbidden: widget.forbidden);
    }
    if (items == null) {
      return ListView(
        key: const Key('paged-loading'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 5; i++)
            const Padding(padding: EdgeInsets.only(bottom: ZSpace.sm), child: ZSkeleton(height: 56)),
        ],
      );
    }
    if (items.isEmpty) {
      return Column(
        children: [
          if (widget.header != null) Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0), child: widget.header),
          Expanded(child: ZStateView(key: const Key('paged-empty'), icon: Icons.inbox_outlined, title: widget.emptyText)),
        ],
      );
    }
    final rows = <Widget>[
      ?widget.header,
      if (widget.bodyBuilder != null)
        widget.bodyBuilder!(context, items)
      else
        for (final item in items)
          Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: widget.itemBuilder(context, item)),
    ];
    final pager = NumberedPager(
      prefix: 'paged',
      page: _page,
      pageSize: _size,
      count: items.length,
      total: _total,
      onPage: _go,
      sizes: widget.sizes,
      onSize: (n) {
        _size = n;
        _go(0);
      },
    );
    // The card keeps its footer with the rows (ref 129); a plain list keeps the pager pinned below.
    if (widget.card) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [ListCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...rows, pager]))],
      );
    }
    return Column(
      children: [
        Expanded(child: ListView(padding: const EdgeInsets.all(ZSpace.md), children: rows)),
        if (_total > _size || (widget.sizes.isNotEmpty && _total > widget.sizes.first)) Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), child: pager),
      ],
    );
  }
}
