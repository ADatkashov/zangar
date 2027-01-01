import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'photo_thumb.dart';
import 'pro_navigation.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 photo viewer: «Фото 1 из 3», the picture full width, swipeable and zoomable, with an optional line under it.
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({
    super.key,
    required this.count,
    required this.start,
    required this.load,
    required this.label,
    required this.failure,
    required this.imageKey,
    required this.retryKey,
    this.caption,
  });

  final int count;
  final int start;

  /// A fresh short-lived view link of photo [index].
  final Future<String> Function(int index) load;

  /// Screen-reader name of photo [index].
  final String Function(int index) label;
  final String failure;
  final Key imageKey;
  final Key retryKey;
  final String? caption;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pages = PageController(initialPage: widget.start);
  late int _index = widget.start;
  bool _zoomed = false; // a zoomed photo is panned, not swiped away

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final title = s['photoPosition'].replaceAll('{n}', '${_index + 1}').replaceAll('{max}', '${widget.count}');
    return ProV31(
      child: Scaffold(
        appBar: proSubAppBar(context, title, centered: true),
        body: SafeArea(
          top: false,
          child: PageView.builder(
            controller: _pages,
            physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
            onPageChanged: (i) => setState(() {
              _index = i;
              _zoomed = false;
            }),
            itemCount: widget.count,
            itemBuilder: (context, i) => _Page(
              screen: widget,
              index: i,
              onZoom: (zoomed) {
                if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatefulWidget {
  const _Page({required this.screen, required this.index, required this.onZoom});
  final PhotoViewerScreen screen;
  final int index;
  final ValueChanged<bool> onZoom;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late Future<String> _link = widget.screen.load(widget.index);
  final TransformationController _transform = TransformationController();

  @override
  void initState() {
    super.initState();
    _transform.addListener(() => widget.onZoom(_transform.value.getMaxScaleOnAxis() > 1.01));
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final screen = widget.screen;
    Widget failed() => Center(
      child: TextButton(
        key: screen.retryKey,
        onPressed: () => setState(() {
          _link = screen.load(widget.index);
        }),
        child: Text('${screen.failure} ${s['retry']}', textAlign: TextAlign.center),
      ),
    );
    return FutureBuilder<String>(
      future: _link,
      builder: (context, snap) {
        if (snap.hasError) return failed();
        final url = snap.data;
        if (url == null) return const Center(child: CircularProgressIndicator());
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              Flexible(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: InteractiveViewer(
                    transformationController: _transform,
                    child: Image(
                      key: screen.imageKey,
                      image: PhotoThumb.image(url),
                      width: double.infinity,
                      fit: BoxFit.contain,
                      semanticLabel: screen.label(widget.index),
                      loadingBuilder: (context, child, progress) => progress == null ? child : const CircularProgressIndicator(),
                      errorBuilder: (_, _, _) => failed(),
                    ),
                  ),
                ),
              ),
              if (screen.caption != null)
                Text(
                  screen.caption!,
                  textAlign: TextAlign.center,
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
            ],
          ),
        );
      },
    );
  }
}
