import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'orders_api.dart';
import 'orders_models.dart';
import '../ui/ref_colors.dart';

/// Where a photo's address comes from: the master's work photo of the order, or a photo of the customer's published review.
typedef PhotoUrlLoader = Future<String> Function();

/// A thumbnail that asks the server for a short-lived URL (never stored) and shows loading and an honest, retryable error.
class RemotePhoto extends StatefulWidget {
  const RemotePhoto({super.key, required this.cacheKey, required this.load, this.fit = BoxFit.cover, this.onTap});
  final String cacheKey;
  final PhotoUrlLoader load;
  final BoxFit fit;
  final VoidCallback? onTap;

  @override
  State<RemotePhoto> createState() => _RemotePhotoState();
}

class _RemotePhotoState extends State<RemotePhoto> {
  late Future<String> _url = widget.load();

  void _retry() {
    setState(() {
      _url = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    // A thumbnail whose address could not be fetched retries on tap; one whose picture failed to load opens the viewer (which retries itself).
    Widget failed({bool urlFailed = false}) => Semantics(
          button: true,
          label: '${s['orHPhotoFail']}. ${s['orHPhotoRetry']}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: urlFailed || widget.onTap == null ? _retry : widget.onTap,
            child: ColoredBox(color: c.tile, child: Center(child: Icon(Icons.refresh_rounded, color: c.hint, size: u(48)))),
          ),
        );
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (snap.hasError) return failed(urlFailed: true);
        if (!snap.hasData) return ColoredBox(color: c.tile, child: const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))));
        // Plain network image: the URL is short-lived and different on every request, so a disk cache keyed by it would never hit.
        final img = Image.network(snap.data!, key: ValueKey(widget.cacheKey), fit: widget.fit, gaplessPlayback: true, loadingBuilder: (_, child, p) => p == null ? child : ColoredBox(color: c.tile), errorBuilder: (_, _, _) => failed());
        return widget.onTap == null ? img : GestureDetector(onTap: widget.onTap, child: img);
      },
    );
  }
}

/// One photo to show full screen.
class ViewerPhoto {
  const ViewerPhoto({required this.id, required this.caption, required this.load});
  final String id;
  final String caption;
  final PhotoUrlLoader load;
}

/// Full-screen viewer: swipe between photos, pinch or double-tap to zoom. Only the real uploaded photos are passed in.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, this.start = 0});
  final List<ViewerPhoto> photos;
  final int start;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _page = PageController(initialPage: widget.start);
  late int _index = widget.start;
  bool _zoomed = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final p = widget.photos;
    return Scaffold(
      key: const Key('photo-viewer'),
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: p.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => _ZoomPage(key: ValueKey(p[i].id), photo: p[i], onZoom: (z) {
            if (z != _zoomed) setState(() => _zoomed = z);
          }),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              IconButton(key: const Key('photo-viewer-close'), tooltip: s['orViewerClose'], onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30)),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  heightFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                    child: Text('${p[_index].caption} · ${s['orViewerOf'].replaceAll('{i}', '${_index + 1}').replaceAll('{n}', '${p.length}')}', key: const Key('photo-viewer-count'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ZoomPage extends StatefulWidget {
  const _ZoomPage({super.key, required this.photo, required this.onZoom});
  final ViewerPhoto photo;
  final ValueChanged<bool> onZoom;
  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> {
  final _t = TransformationController();
  late Future<String> _url = widget.photo.load();
  TapDownDetails? _tap;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final zoomedIn = _t.value.getMaxScaleOnAxis() > 1.05;
    if (zoomedIn) {
      _t.value = Matrix4.identity();
    } else {
      final p = _tap?.localPosition ?? Offset.zero;
      _t.value = Matrix4.identity()
        ..translateByDouble(-p.dx * 1.5, -p.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1, 1);
    }
    widget.onZoom(!zoomedIn);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s['orHPhotoFail'], style: const TextStyle(color: Colors.white, fontSize: 18)),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => setState(() {
                _url = widget.photo.load();
              }), child: Text(s['orHPhotoRetry'])),
            ]),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return GestureDetector(
          onDoubleTapDown: (d) => _tap = d,
          onDoubleTap: _toggleZoom,
          child: InteractiveViewer(
            key: const Key('photo-zoom'),
            transformationController: _t,
            minScale: 1,
            maxScale: 5,
            onInteractionEnd: (_) => widget.onZoom(_t.value.getMaxScaleOnAxis() > 1.05),
            child: Center(child: Image.network(snap.data!, fit: BoxFit.contain, loadingBuilder: (_, child, p) => p == null ? child : const Center(child: CircularProgressIndicator()), errorBuilder: (_, _, _) => Center(child: Text(s['orHPhotoFail'], style: const TextStyle(color: Colors.white))))),
          ),
        );
      },
    );
  }
}

/// Stage gallery: "До / В процессе / После" segments over the real photos of the master. A stage with no photos is simply not offered.
class WorkPhotoGallery extends StatefulWidget {
  const WorkPhotoGallery({super.key, required this.orderId, required this.photos, required this.api});
  final String orderId;
  final List<OrderPhotoRef> photos;
  final OrdersApi api;

  @override
  State<WorkPhotoGallery> createState() => _WorkPhotoGalleryState();
}

class _WorkPhotoGalleryState extends State<WorkPhotoGallery> {
  String? _kind;

  static const _kinds = ['before', 'evidence', 'after'];

  String _label(Strings s, String k) => switch (k) { 'before' => s['orHBefore'], 'after' => s['orHAfter'], _ => s['orHDuring'] };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final kinds = [for (final k in _kinds) if (widget.photos.any((p) => p.kind == k)) k];
    if (kinds.isEmpty) {
      return Padding(padding: EdgeInsets.symmetric(horizontal: u(45)), child: Text(s['orHPhotosEmpty'], key: const Key('work-photos-empty'), style: zHomeText(size: u(28), color: c.hint, height: 1.3)));
    }
    final kind = kinds.contains(_kind) ? _kind! : kinds.first;
    final shown = [for (final p in widget.photos) if (p.kind == kind) p];
    final viewer = [for (final p in shown) ViewerPhoto(id: 'work-${p.id}', caption: _label(s, kind), load: () => widget.api.workPhotoUrl(widget.orderId, p.id))];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: u(45)),
        child: Wrap(spacing: u(14), runSpacing: u(10), children: [
          for (final k in kinds)
            Semantics(
              button: true,
              selected: k == kind,
              label: '${_label(s, k)}, ${widget.photos.where((p) => p.kind == k).length}',
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('photo-kind-$k'),
                onTap: () => setState(() => _kind = k),
                child: Container(
                  constraints: BoxConstraints(minHeight: u(80)),
                  padding: EdgeInsets.symmetric(horizontal: u(32), vertical: u(10)),
                  decoration: BoxDecoration(color: k == kind ? c.accent : c.card, border: k == kind ? null : Border.all(color: c.cardBorder), borderRadius: BorderRadius.circular(u(40))),
                  child: Text('${_label(s, k)} · ${widget.photos.where((p) => p.kind == k).length}', style: zHomeText(size: u(28), weight: FontWeight.w800, color: k == kind ? onAccent(context) : c.ink)),
                ),
              ),
            ),
        ]),
      ),
      SizedBox(height: u(20)),
      SizedBox(
        height: u(260),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: u(45)),
          itemCount: shown.length,
          separatorBuilder: (_, _) => SizedBox(width: u(18)),
          itemBuilder: (context, i) => ClipRRect(
            borderRadius: BorderRadius.circular(u(26)),
            child: SizedBox(
              width: u(260),
              height: u(260),
              child: Semantics(
                button: true,
                label: '${_label(s, kind)}, ${s['orViewerOf'].replaceAll('{i}', '${i + 1}').replaceAll('{n}', '${shown.length}')}',
                excludeSemantics: true,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RemotePhoto(
                      key: ValueKey('thumb-${shown[i].id}'),
                      cacheKey: 'work-${shown[i].id}',
                      load: () => widget.api.workPhotoUrl(widget.orderId, shown[i].id),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => PhotoViewer(photos: viewer, start: i))),
                    ),
                    Positioned(
                      right: u(16),
                      bottom: u(16),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: u(20), vertical: u(8)),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(40))),
                        child: Text(_label(s, kind), style: zHomeText(size: u(22), weight: FontWeight.w700, color: const Color(0xFF1D1B2E))),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
