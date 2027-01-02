import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../../disputes/models.dart';
import '../../realtime/live.dart';
import '../localization/loc.dart';
import '../table/table_kit.dart';
import '../wired/failure.dart';

/// Server-paged list whose filters stay on screen in every state. [header] receives the last loaded page (KPI, counts);
/// a new [queryKey] goes back to the first page. One scroll surface, so large text never overflows.
class ServerList<P> extends StatefulWidget {
  const ServerList({
    super.key,
    required this.queryKey,
    required this.fetch,
    required this.total,
    required this.count,
    required this.header,
    required this.body,
    required this.emptyText,
    this.emptyBody,
    this.emptyGlyph,
    this.footer,
    this.pageSize = 20,
    this.filters,
    this.sizes = const [10, 20, 50],
    this.topics = LiveTopics.finance,
    this.bare = false,
    this.gutter = ZSpace.md,
  });

  /// Live signals that read the current page again.
  final Set<String> topics;

  final Object queryKey;
  final Future<P> Function(int offset, int limit) fetch;
  final int Function(P page) total;
  final int Function(P page) count;
  final Widget Function(BuildContext context, P? page) header;
  final Widget Function(BuildContext context, P page) body;
  final String emptyText;

  /// The explanation under [emptyText] and the icon of the V3.1 empty state.
  final String? emptyBody;
  final ZV31Glyph? emptyGlyph;

  /// Drawn under the rows and under the empty state alike: what the screen says whether or not there are rows.
  final Widget Function(BuildContext context)? footer;

  /// V3.1: no card around the rows, the body draws its own table.
  final bool bare;
  final double gutter;
  final int pageSize;

  /// Search and filters; drawn with the rows and the pager inside one card (refs 096, 181).
  final Widget Function(BuildContext context, P? page)? filters;
  final List<int> sizes;

  @override
  State<ServerList<P>> createState() => ServerListState<P>();
}

class ServerListState<P> extends State<ServerList<P>> {
  P? _data;
  Object? _error;
  bool _loading = true;
  int _page = 0;
  int _generation = 0;
  late int _size = widget.pageSize;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(ServerList<P> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.queryKey != widget.queryKey) {
      _page = 0;
      reload();
    }
  }

  Future<void> reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.fetch(_page * _size, _size);
      if (!mounted || generation != _generation) return;
      if (widget.count(r) == 0 && _page > 0) {
        _page = 0;
        await reload();
        return;
      }
      setState(() {
        _data = r;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = null;
        _error = e;
        _loading = false;
      });
    }
  }

  /// The same page again, without skeletons; a failed read keeps what is shown.
  Future<void> _reloadSilently() async {
    if (_loading) return;
    final generation = _generation;
    final page = _page;
    await silently(() => widget.fetch(page * _size, _size), (r) {
      if (!mounted || generation != _generation) return;
      // The page emptied under the operator: go back to the first one.
      if (widget.count(r) == 0 && page > 0) {
        _page = 0;
        unawaited(reload());
        return;
      }
      setState(() {
        _data = r;
        _error = null;
      });
    });
  }

  void _go(int page) {
    _page = page;
    reload();
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: widget.topics, onRefresh: _reloadSilently, child: _list(context));

  Widget _list(BuildContext context) {
    final l = Loc.of(context);
    final data = _data;
    final error = _error;
    final denied = error is ControlApiException && error.forbidden;
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        key: const Key('ops-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(widget.gutter),
        children: _sections([
          widget.header(context, data),
          const SizedBox(height: ZSpace.sm),
          _frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.filters != null) ...[widget.filters!(context, data), const SizedBox(height: ZSpace.sm)],
                if (error != null)
                  SizedBox(height: 280, child: _failed(l, error, denied))
                else if (data == null || _loading)
                  if (widget.bare)
                    ZV31Skeleton(label: l['pay.v31.loading'])
                  else
                    for (var i = 0; i < 3; i++)
                      const Padding(
                        padding: EdgeInsets.only(bottom: ZSpace.md),
                        child: ZSkeleton(height: 72),
                      )
                else if (widget.count(data) == 0)
                  if (widget.bare) _none() else SizedBox(height: 240, child: _none())
                else ...[
                  widget.body(context, data),
                  // V3.1 frames draw no footer under a list that fits one page.
                  if (!widget.bare || widget.total(data) > widget.sizes.first) _pager(data),
                ],
                if (widget.footer != null && error == null && data != null && !_loading) widget.footer!(context),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  /// V3.1 builds the whole page at once, so rows below a tall phone header exist before they are scrolled to.
  List<Widget> _sections(List<Widget> parts) => widget.bare ? [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: parts)] : parts;

  Widget _failed(Loc l, Object error, bool denied) {
    final key = Key(denied ? 'ops-forbidden' : 'ops-error');
    final title = denied ? l['op.forbidden'] : l['op.failed'];
    if (widget.bare) {
      return denied
          ? ZV31State.noAccess(key: key, title: title)
          : ZV31State.error(key: key, title: title, body: failureText(l, error), action: l['retry'], onAction: reload);
    }
    return ZStateView(
      key: key,
      icon: denied ? Icons.lock_outline : Icons.error_outline,
      title: title,
      message: denied ? null : failureText(l, error),
      actionLabel: denied ? null : l['retry'],
      onAction: denied ? null : reload,
    );
  }

  Widget _none() => widget.bare
      ? ZV31State.empty(key: const Key('ops-empty'), title: widget.emptyText, body: widget.emptyBody, glyph: widget.emptyGlyph)
      : ZStateView(key: const Key('ops-empty'), icon: Icons.inbox_outlined, title: widget.emptyText);

  Widget _frame({required Widget child}) => widget.bare ? child : ListCard(child: child);

  Widget _pager(P data) => NumberedPager(
    prefix: 'ops',
    page: _page,
    pageSize: _size,
    count: widget.count(data),
    total: widget.total(data),
    onPage: _go,
    sizes: widget.sizes,
    onSize: (n) {
      _size = n;
      _go(0);
    },
  );
}
