import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'order_history_screen.dart';
import 'strings.dart';
import 'order_surface.dart';
import 'order_v31.dart';
import '../realtime/live_reload.dart';

/// Ref-24 inline strip: «Фото с места работ» — first thumbnails plus an
/// «ещё» tile into the full photo report (ref 27). Loads when the section
/// first appears (specialist assigned), never before.
class OrderInlinePhotos extends StatefulWidget {
  const OrderInlinePhotos({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderInlinePhotos> createState() => _OrderInlinePhotosState();
}

class _OrderInlinePhotosState extends State<OrderInlinePhotos> with LiveReload<OrderInlinePhotos> {
  List<OrderPhoto>? _photos;
  final Map<String, Future<String>> _thumbFutures = {};

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final photos = await widget.api.photos(widget.order.id);
    if (mounted) setState(() => _photos = photos);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _photos = const []);
    }
  }

  Future<String> _url(String photoId) =>
      _thumbFutures.putIfAbsent(photoId, () => widget.api.photoViewUrl(widget.order.id, photoId));

  void _openReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderPhotosScreen(api: widget.api, order: widget.order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final photos = _photos;
    Widget thumb(OrderPhoto photo) => Material(
      color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('inline-photo-${photo.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: _openReport,
        child: SizedBox(
          width: 84,
          height: 84,
          child: FutureBuilder<String>(
            future: _url(photo.id),
            builder: (context, snap) {
              final url = snap.data;
              if (snap.hasError) {
                return const Center(child: Icon(Icons.broken_image_outlined, color: BizColors.brand, size: 26));
              }
              if (url == null) {
                return const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)));
              }
              return ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) =>
                      const Center(child: Icon(Icons.broken_image_outlined, color: BizColors.brand, size: 26)),
                ),
              );
            },
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['photosOnSite'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        OrderSurface(
          child: photos == null
              ? const ZSkeleton(height: 84)
              : photos.isEmpty
              ? Text(s['photosEmpty'], style: t.bodyMedium?.copyWith(color: z.muted))
              : Wrap(
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.sm,
                  children: [
                    for (final photo in photos.take(3)) thumb(photo),
                    if (photos.length > 3)
                      Material(
                        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const Key('inline-photos-more'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: _openReport,
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.photo_camera_outlined, color: BizColors.brand, size: 26),
                                Text(
                                  s['photoMore'],
                                  style: t.bodySmall?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// «Фотоотчёт» of the order under way (BZ-V3-035): the counts before and after, opening the report (BZ-V3-055).
class OrderPhotoReportRow extends StatefulWidget {
  const OrderPhotoReportRow({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderPhotoReportRow> createState() => _OrderPhotoReportRowState();
}

class _OrderPhotoReportRowState extends State<OrderPhotoReportRow> with LiveReload<OrderPhotoReportRow> {
  List<OrderPhoto>? _photos;

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final photos = await widget.api.photos(widget.order.id);
    if (mounted) setState(() => _photos = photos);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await liveReload();
    } catch (_) {
      // the row shows no counts; the report itself offers a retry
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderPhotosScreen(api: widget.api, order: widget.order)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final photos = _photos;
    int of(String kind) => photos!.where((p) => p.kind == kind).length;
    return ZV31ListRow(
      key: const Key('order-photo-report'),
      title: s['completePhotoReport'],
      subtitle: photos == null ? null : s['completePhotosCount'].replaceAll('{before}', '${of('before')}').replaceAll('{after}', '${of('after')}'),
      leading: const OrderIconTile(Icons.photo_camera_outlined),
      onTap: _open,
    );
  }
}
