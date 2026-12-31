import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart';
import '../home/home_http.dart';
import '../ui/strings.dart';
import 'order_photos.dart';
import 'orders_widgets.dart';

/// The customer's own photos of the problem, attached at checkout (Home Services `/booking-requests/{id}/problem-photos`).
abstract interface class ProblemPhotosApi {
  /// Ids of the photos that finished uploading.
  Future<List<String>> problemPhotoIds(String orderId);

  /// A short-lived read URL.
  Future<String> problemPhotoUrl(String orderId, String photoId);
}

/// The API the history screen can use, or null for a backend without it. The real backend is reached through the
/// transport it already shares with its Home calls.
ProblemPhotosApi? problemPhotosApi(Object api) => switch (api) {
      ProblemPhotosApi own => own,
      HomeDelegate backend => HttpProblemPhotos(backend.homeHttp.transport),
      _ => null,
    };

class HttpProblemPhotos implements ProblemPhotosApi {
  const HttpProblemPhotos(this.transport);
  final BookingTransport transport;

  @override
  Future<List<String>> problemPhotoIds(String orderId) async {
    final list = await transport.json(() => transport.get(transport.uri('/api/v1/booking-requests/$orderId/problem-photos'))) as List<dynamic>;
    return [
      for (final j in list)
        if ((j as Map<String, dynamic>)['status'] == 'uploaded') j['id'] as String,
    ];
  }

  @override
  Future<String> problemPhotoUrl(String orderId, String photoId) async {
    final j = await transport.json(() => transport.get(transport.uri('/api/v1/booking-requests/$orderId/problem-photos/$photoId/view'))) as Map<String, dynamic>;
    return j['url'] as String;
  }
}

/// "Фото проблемы" of the order history. Nothing is drawn when the order has none.
class ProblemPhotoSection extends StatefulWidget {
  const ProblemPhotoSection({super.key, required this.orderId, required this.count, required this.api});
  final String orderId;
  final int count;
  final ProblemPhotosApi api;

  @override
  State<ProblemPhotoSection> createState() => _ProblemPhotoSectionState();
}

class _ProblemPhotoSectionState extends State<ProblemPhotoSection> {
  Future<List<String>>? _ids;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProblemPhotoSection old) {
    super.didUpdateWidget(old);
    if (old.orderId != widget.orderId || old.count != widget.count) _load();
  }

  void _load() {
    _ids = widget.count > 0 ? widget.api.problemPhotoIds(widget.orderId) : null;
  }

  @override
  Widget build(BuildContext context) {
    if (_ids == null) return const SizedBox.shrink();
    final s = Strings.of(context);
    final u = context.hpx;
    return FutureBuilder<List<String>>(
      future: _ids,
      builder: (context, snap) {
        final ids = snap.data ?? const <String>[];
        if (snap.connectionState == ConnectionState.done && !snap.hasError && ids.isEmpty) return const SizedBox.shrink();
        return Column(key: const Key('problem-photos'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OrderSectionTitle(s['orHMyPhotos']),
          if (snap.hasError && snap.connectionState == ConnectionState.done)
            TextButton.icon(key: const Key('problem-photos-retry'), onPressed: () => setState(_load), icon: const Icon(Icons.refresh_rounded), label: Text('${s['orHPhotoFail']}. ${s['orHPhotoRetry']}'))
          else
            SizedBox(
              height: u(260),
              child: snap.connectionState != ConnectionState.done
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: u(45)),
                      itemCount: ids.length,
                      separatorBuilder: (_, _) => SizedBox(width: u(18)),
                      itemBuilder: (context, i) => _thumb(context, ids, i),
                    ),
            ),
        ]);
      },
    );
  }

  Widget _thumb(BuildContext context, List<String> ids, int i) {
    final s = Strings.of(context);
    final u = context.hpx;
    Future<String> url(String id) => widget.api.problemPhotoUrl(widget.orderId, id);
    final viewer = [for (final id in ids) ViewerPhoto(id: 'problem-$id', caption: s['orHMyPhotos'], load: () => url(id))];
    return ClipRRect(
      borderRadius: BorderRadius.circular(u(26)),
      child: SizedBox(
        width: u(260),
        child: Semantics(
          button: true,
          label: '${s['orHMyPhotos']}, ${s['orViewerOf'].replaceAll('{i}', '${i + 1}').replaceAll('{n}', '${ids.length}')}',
          excludeSemantics: true,
          child: RemotePhoto(
            key: ValueKey('problem-thumb-${ids[i]}'),
            cacheKey: 'problem-${ids[i]}',
            load: () => url(ids[i]),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => PhotoViewer(photos: viewer, start: i))),
          ),
        ),
      ),
    );
  }
}
