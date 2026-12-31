import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import 'job_cards.dart';
import 'photo_thumb.dart';
import 'strings.dart';

/// The photos the customer attached to the order, so the specialist sees the problem before arriving.
/// Takes no room when there are none. No owner reference shows this block; it follows the job sub-cards.
class ClientPhotosCard extends StatefulWidget {
  const ClientPhotosCard({super.key, required this.api, required this.jobId});
  final JobsApi api;
  final String jobId;

  @override
  State<ClientPhotosCard> createState() => _ClientPhotosCardState();
}

class _ClientPhotosCardState extends State<ClientPhotosCard> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; // scrolling away must not load again

  late final JobProblemPhotoApi? _api = problemPhotosOf(widget.api);
  final Map<String, Future<String>> _links = {};
  List<String> _ids = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = _api;
    if (api == null) return;
    try {
      final ids = await api.problemPhotos(widget.jobId);
      if (mounted) {
        setState(() {
          _ids = ids;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// One link per thumbnail, so a rebuild does not ask again; the viewer asks for a fresh one.
  /// A failed request is forgotten, so the next rebuild asks again.
  Future<String> _thumbLink(String id) =>
      _links[id] ??= _api!.problemPhotoUrl(widget.jobId, id).onError<Object>((e, st) {
        _links.remove(id);
        Error.throwWithStackTrace(e, st);
      });

  Future<void> _open(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _ClientPhotoViewer(
          count: _ids.length,
          start: index,
          load: (i) => _api!.problemPhotoUrl(widget.jobId, _ids[i]),
        ),
      ),
    );
    // Thumbnails that failed (link or download) load again with fresh links.
    if (mounted) setState(_links.clear);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_ids.isEmpty && !_failed) return const SizedBox.shrink();
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: JobRefCard(
        key: const Key('client-photos'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.photo_library_outlined, color: z.primary, size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    s['clientPhotos'],
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: z.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            if (_failed) ...[
              Text(s['clientPhotosError'], style: TextStyle(fontSize: 15, color: z.muted)),
              TextButton(key: const Key('client-photos-retry'), onPressed: _load, child: Text(s['retry'])),
            ] else
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  for (final (i, id) in _ids.indexed)
                    Semantics(
                      button: true,
                      label: s['a11yClientPhoto'].replaceAll('{n}', '${i + 1}'),
                      child: GestureDetector(
                        key: Key('client-photo-$id'),
                        onTap: () => _open(i),
                        child: PhotoThumb(load: () => _thumbLink(id), size: 88, radius: 14),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Full screen, swipeable and zoomable.
class _ClientPhotoViewer extends StatefulWidget {
  const _ClientPhotoViewer({required this.count, required this.start, required this.load});
  final int count;
  final int start;
  final Future<String> Function(int index) load;

  @override
  State<_ClientPhotoViewer> createState() => _ClientPhotoViewerState();
}

class _ClientPhotoViewerState extends State<_ClientPhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.start);
  bool _zoomed = false; // a zoomed photo is panned, not swiped away

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.of(context)['clientPhotos'])),
      body: PageView.builder(
        controller: _pages,
        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (_) => setState(() => _zoomed = false),
        itemCount: widget.count,
        itemBuilder: (context, i) => _ClientPhotoPage(
          number: i + 1,
          load: () => widget.load(i),
          onZoom: (zoomed) {
            if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
          },
        ),
      ),
    );
  }
}

class _ClientPhotoPage extends StatefulWidget {
  const _ClientPhotoPage({required this.number, required this.load, required this.onZoom});
  final int number;
  final Future<String> Function() load;
  final ValueChanged<bool> onZoom;

  @override
  State<_ClientPhotoPage> createState() => _ClientPhotoPageState();
}

class _ClientPhotoPageState extends State<_ClientPhotoPage> {
  late Future<String> _link = widget.load();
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
    Widget failed() => Center(
      child: TextButton(
        key: const Key('client-photo-view-retry'),
        onPressed: () => setState(() {
          _link = widget.load();
        }),
        child: Text('${s['clientPhotosError']} ${s['retry']}', textAlign: TextAlign.center),
      ),
    );
    return FutureBuilder<String>(
      future: _link,
      builder: (context, snap) {
        if (snap.hasError) return failed();
        final url = snap.data;
        if (url == null) return const Center(child: CircularProgressIndicator());
        return InteractiveViewer(
          transformationController: _transform,
          child: Center(
            child: Image(
              key: const Key('client-photo-view'),
              image: PhotoThumb.image(url),
              fit: BoxFit.contain,
              semanticLabel: s['a11yClientPhoto'].replaceAll('{n}', '${widget.number}'),
              loadingBuilder: (context, child, progress) => progress == null ? child : const CircularProgressIndicator(),
              errorBuilder: (_, _, _) => failed(),
            ),
          ),
        );
      },
    );
  }
}
