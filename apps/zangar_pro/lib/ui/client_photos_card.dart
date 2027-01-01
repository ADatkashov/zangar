import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import 'photo_thumb.dart';
import 'photo_viewer_screen.dart';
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
    final strings = Strings.of(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(
          count: _ids.length,
          start: index,
          load: (i) => _api!.problemPhotoUrl(widget.jobId, _ids[i]),
          label: (i) => strings['a11yClientPhoto'].replaceAll('{n}', '${i + 1}'),
          failure: strings['clientPhotosError'],
          imageKey: const Key('client-photo-view'),
          retryKey: const Key('client-photo-view-retry'),
          caption: strings['clientPhotoCaption'],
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
      padding: const EdgeInsets.only(top: 12),
      // V3.1: the pictures stand on the page itself, three in a row.
      child: KeyedSubtree(
        key: const Key('client-photos'),
        child: _failed
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s['clientPhotosError'], style: TextStyle(fontSize: 15, color: z.muted)),
                  TextButton(key: const Key('client-photos-retry'), onPressed: _load, child: Text(s['retry'])),
                ],
              )
            : LayoutBuilder(
                builder: (context, box) {
                  final side = (box.maxWidth - 2 * ZSpace.sm) / 3;
                  return Wrap(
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
                            child: PhotoThumb(load: () => _thumbLink(id), size: side, height: side * 0.94, radius: 12),
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
