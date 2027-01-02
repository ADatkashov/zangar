import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/problem_photos.dart';
import 'biz_colors.dart';
import 'order_surface.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// «Фото от клиента» (ref 18): the problem photos the server holds for this order. Absent when the order
/// has none; the company cannot add to them, so there is no «Добавить» tile.
class OrderProblemPhotos extends StatefulWidget {
  const OrderProblemPhotos({super.key, required this.api, required this.order, this.plain = false});
  final OrdersApi api;
  final Order order;

  /// Thumbnails only, without the titled card (the V3.1 new-order screen).
  final bool plain;

  @override
  State<OrderProblemPhotos> createState() => _OrderProblemPhotosState();
}

class _OrderProblemPhotosState extends State<OrderProblemPhotos> with LiveReload<OrderProblemPhotos> {
  late final ProblemPhotosApi? _api = ProblemPhotosApi.forOrders(widget.api);
  List<String>? _ids;
  bool _failed = false;
  final Map<String, Future<String>> _urls = {};

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final api = _api;
    if (api == null || widget.order.problemPhotoCount == 0) return;
    final ids = await api.problemPhotos(widget.order.id);
    if (mounted) setState(() { _ids = ids; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    if (widget.order.problemPhotoCount > 0) _load();
  }

  Future<void> _load() async {
    final api = _api;
    if (api == null) return;
    setState(() => _failed = false);
    try {
      final ids = await api.problemPhotos(widget.order.id);
      if (mounted) setState(() => _ids = ids);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(String id) async {
    final s = Strings.of(context);
    String? url;
    try {
      url = await _api!.problemPhotoUrl(widget.order.id, id);
    } catch (_) {
      url = null;
    }
    if (!mounted) return;
    final failed = Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['photoViewFailed']));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('problem-photo-dialog'),
        contentPadding: EdgeInsets.zero,
        content: url == null ? failed : InteractiveViewer(child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, _, _) => failed)),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Widget _thumb(String id) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const broken = Center(child: Icon(Icons.broken_image_outlined, color: BizColors.brand, size: 28));
    final s = Strings.of(context);
    final number = (_ids?.indexOf(id) ?? 0) + 1;
    return Semantics(
      button: true,
      label: '${s['clientPhotos'].replaceAll('{count}', '${_ids?.length ?? 1}')} $number',
      child: Material(
      color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('problem-photo-$id'),
        onTap: () => _open(id),
        child: SizedBox(
          width: 104,
          height: 104,
          child: FutureBuilder<String>(
            future: _urls.putIfAbsent(id, () => _api!.problemPhotoUrl(widget.order.id, id)),
            builder: (context, snap) => snap.hasError
                ? broken
                : snap.data == null
                ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                : Image.network(snap.data!, fit: BoxFit.cover, errorBuilder: (_, _, _) => broken),
          ),
        ),
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ids = _ids;
    if (_api == null || widget.order.problemPhotoCount == 0 || (ids != null && ids.isEmpty)) return const SizedBox.shrink();
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final content = _failed
        ? TextButton(key: const Key('problem-photos-retry'), onPressed: _load, child: Text('${s['photosError']} ${s['retry']}'))
        : ids == null
        ? const ZSkeleton(height: 104)
        : Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [for (final id in ids) _thumb(id)]);
    if (widget.plain) return Padding(key: const Key('problem-photos-card'), padding: const EdgeInsets.only(top: ZSpace.sm), child: content);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: OrderSurface(
        key: const Key('problem-photos-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.photo_library_outlined, color: BizColors.brand, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Text(
                    s['clientPhotos'].replaceAll('{count}', '${ids?.length ?? widget.order.problemPhotoCount}'),
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            content,
          ],
        ),
      ),
    );
  }
}
