import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'photo_thumb.dart';
import 'strings.dart';

/// Screen-reader name of an uploaded photo, numbered within its kind.
String photoLabel(Strings s, List<JobPhoto> photos, JobPhoto photo) {
  final sameKind = [
    for (final p in photos)
      if (p.kind == photo.kind && p.status == PhotoStatus.uploaded) p.id,
  ];
  return s['a11yPhoto']
      .replaceAll('{kind}', s['photoKind_${photo.kind.name}'])
      .replaceAll('{n}', '${sameKind.indexOf(photo.id) + 1}');
}

/// Screen-reader name of a picked photo that is not on the server yet.
String newPhotoLabel(Strings s, String kind) =>
    s['a11yPhotoNew'].replaceAll('{kind}', s['photoKind_$kind']);

/// V3.1 photo row: square tiles, three to a row, then whatever follows them (pending uploads, the «Снять» tile).
/// There is no delete badge: the Pro API has no endpoint to delete an uploaded photo (reserve/confirm/view only).
class PhotoGrid extends StatelessWidget {
  const PhotoGrid({super.key, required this.photos, required this.viewUrl, required this.onOpen, this.trailing = const []});

  final List<JobPhoto> photos;
  final Future<String> Function(JobPhoto photo) viewUrl;
  final ValueChanged<JobPhoto> onOpen;

  /// Builders of the tiles after the photos, given the side of a tile.
  final List<Widget Function(double side)> trailing;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = ZSpace.sm;
        final side = (c.maxWidth - 2 * gap) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final p in photos)
              Semantics(
                button: true,
                label: photoLabel(s, photos, p),
                child: GestureDetector(
                  key: Key('photo-${p.id}'),
                  onTap: () => onOpen(p),
                  child: PhotoThumb(load: () => viewUrl(p), size: side, radius: 12),
                ),
              ),
            for (final tile in trailing) tile(side),
          ],
        );
      },
    );
  }
}
