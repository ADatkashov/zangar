import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart';
import '../localization/loc.dart';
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
    this.pageSize = 20,
  });

  final Object queryKey;
  final Future<P> Function(int offset, int limit) fetch;
  final int Function(P page) total;
  final int Function(P page) count;
  final Widget Function(BuildContext context, P? page) header;
  final Widget Function(BuildContext context, P page) body;
  final String emptyText;
  final int pageSize;

  @override
  State<ServerList<P>> createState() => ServerListState<P>();
}

class ServerListState<P> extends State<ServerList<P>> {
  P? _data;
  Object? _error;
  bool _loading = true;
  int _page = 0;
  int _generation = 0;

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
      final r = await widget.fetch(_page * widget.pageSize, widget.pageSize);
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

  void _go(int page) {
    _page = page;
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final data = _data;
    final error = _error;
    final denied = error is ControlApiException && error.forbidden;
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        key: const Key('ops-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          widget.header(context, data),
          const SizedBox(height: ZSpace.sm),
          if (error != null)
            SizedBox(
              height: 280,
              child: ZStateView(
                key: Key(denied ? 'ops-forbidden' : 'ops-error'),
                icon: denied ? Icons.lock_outline : Icons.error_outline,
                title: denied ? l['op.forbidden'] : l['op.failed'],
                message: denied ? null : failureText(l, error),
                actionLabel: denied ? null : l['retry'],
                onAction: denied ? null : reload,
              ),
            )
          else if (data == null || _loading)
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: ZSpace.md),
                child: ZSkeleton(height: 72),
              )
          else if (widget.count(data) == 0)
            SizedBox(
              height: 240,
              child: ZStateView(
                key: const Key('ops-empty'),
                icon: Icons.inbox_outlined,
                title: widget.emptyText,
              ),
            )
          else ...[widget.body(context, data), _pager(context, l, data)],
        ],
      ),
    );
  }

  Widget _pager(BuildContext context, Loc l, P data) {
    final total = widget.total(data);
    final from = _page * widget.pageSize + 1;
    final to = _page * widget.pageSize + widget.count(data);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (total > widget.pageSize)
          IconButton(
            key: const Key('ops-prev'),
            tooltip: l['op.prev'],
            onPressed: _page == 0 ? null : () => _go(_page - 1),
            icon: const Icon(Icons.chevron_left),
          ),
        Flexible(
          child: Text(
            '$from–$to ${l['op.of']} $total',
            key: const Key('ops-range'),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ),
        if (total > widget.pageSize)
          IconButton(
            key: const Key('ops-next'),
            tooltip: l['op.next'],
            onPressed: to >= total ? null : () => _go(_page + 1),
            icon: const Icon(Icons.chevron_right),
          ),
      ],
    );
  }
}
