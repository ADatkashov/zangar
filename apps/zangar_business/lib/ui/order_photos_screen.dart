import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel;
import 'order_v31.dart';
import 'strings.dart';
import 'v31_work_theme.dart';
import 'work_report_controller.dart';

/// The order photo report (BZ-V3-055) with fresh view URLs and the report history.
class OrderPhotosScreen extends StatefulWidget {
  const OrderPhotosScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderPhotosScreen> createState() => _OrderPhotosScreenState();
}

class _OrderPhotosScreenState extends State<OrderPhotosScreen> with LiveReload<OrderPhotosScreen> {
  List<OrderPhoto>? _photos;
  bool _failed = false;
  String _tab = 'before';
  final Map<String, Future<String>> _thumbFutures = {};

  late final WorkReportController? _work = WorkReportController.forOrder(widget.api, widget.order);

  @override
  void dispose() {
    _work?.dispose();
    super.dispose();
  }

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final photos = await widget.api.photos(widget.order.id);
    if (!mounted) return;
    setState(() { _photos = photos; _failed = false; });
    if (!(_work?.busy ?? true)) await _work!.load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<String> _thumbUrl(String photoId) => _thumbFutures.putIfAbsent(
        photoId,
        () => widget.api.photoViewUrl(widget.order.id, photoId),
      );

  Future<void> _openPhoto(OrderPhoto photo) async {
    final s = Strings.of(context);
    String? url;
    try {
      url = await widget.api.photoViewUrl(widget.order.id, photo.id);
    } catch (_) {
      url = null;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('report-photo-dialog'),
        contentPadding: EdgeInsets.zero,
        content: url == null
            ? Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['photoViewFailed']))
            : InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Text(s['photoViewFailed']),
                  ),
                ),
              ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Future<void> _history(Strings s) async {
    List<OrderEvent> events = const [];
    try {
      events = [
        for (final e in await widget.api.events(widget.order.id))
          if (e.action.contains('photo') || e.action == 'complete') e,
      ];
    } catch (_) {
      events = const [];
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => V31WorkTheme(
        child: Builder(
          builder: (dialog) => OrderDialog(
            key: const Key('report-history-dialog'),
            title: s['photoHistoryRow'],
            body: events.isEmpty
                ? s['historyEmpty']
                : [for (final e in events) '${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)} · ${formatDayTime(s, e.at)}'].join('\n'),
            actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(s['close']))],
          ),
        ),
      ),
    );
  }

  Widget _thumb(ZV31 z, OrderPhoto photo) {
    final broken = Center(child: Icon(Icons.broken_image_outlined, color: z.inkMuted, size: 28));
    return Material(
      key: Key('report-photo-${photo.id}'),
      color: z.surfaceAlt,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(z.radiusThumb),
      child: InkWell(
        onTap: () => _openPhoto(photo),
        child: SizedBox.square(
          dimension: 106,
          child: FutureBuilder<String>(
            future: _thumbUrl(photo.id),
            builder: (context, snap) {
              final url = snap.data;
              if (snap.hasError) return broken;
              if (url == null) return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
              return Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => broken);
            },
          ),
        ),
      ),
    );
  }

  Widget _tabButton(ZV31 z, String tab, String label) {
    final selected = _tab == tab;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? z.surface : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusThumb), side: selected ? BorderSide(color: z.controlBorder) : BorderSide.none),
          child: InkWell(
            key: Key('report-tab-$tab'),
            borderRadius: BorderRadius.circular(z.radiusThumb),
            onTap: () => setState(() => _tab = tab),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(child: Text(label, textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: selected ? z.ink : z.inkMuted))),
            ),
          ),
        ),
      ),
    );
  }

  /// BZ-V3-055: before and after as a switch, the photos, the master's comment as the server stored it.
  @override
  Widget build(BuildContext context) => OrderFlowScaffold(body: Builder(builder: _body));

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final photos = _photos;
    final work = _work;
    if (_failed && photos == null) {
      return BizErrorState(key: const Key('report-photos-error'), title: s['photosError'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final shown = [for (final p in photos ?? const <OrderPhoto>[]) if (p.kind == _tab) p];
    return ListView(
      key: const Key('order-photos-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        if (photos == null)
          const ZSkeleton(key: Key('report-photos-loading'), height: 220)
        else ...[
          Container(
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
            child: Row(children: [_tabButton(z, 'before', s['photoBeforeTab']), _tabButton(z, 'after', s['photoAfterTab'])]),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Text(s['photosEmpty'], style: ZV31Text.body.copyWith(color: z.inkMuted))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [for (final photo in shown) _thumb(z, photo)]),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(s['photoUploadedNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ],
        if (work != null)
          ListenableBuilder(
            listenable: work,
            builder: (context, _) {
              final comment = work.report?.note?.comment ?? '';
              if (comment.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OrderHeading(s['masterCommentTitle']),
                const SizedBox(height: 8),
                OrderTextBlock(children: [Text(comment, key: const Key('master-comment-text'), style: ZV31Text.body.copyWith(color: z.ink))]),
              ]);
            },
          ),
        const SizedBox(height: 8),
        ZV31ListRow(
          key: const Key('report-history-row'),
          title: s['photoHistoryRow'],
          leading: const OrderIconTile(Icons.schedule_outlined),
          onTap: photos == null ? null : () => _history(s),
        ),
      ],
    );
  }
}
