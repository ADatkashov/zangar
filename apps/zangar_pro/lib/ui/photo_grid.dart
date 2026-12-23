import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'photo_thumb.dart';
import 'strings.dart';

/// Header of the photo block (refs 49-52): title on the left and the
/// "N из 20" counter on the right. [max] mirrors the server per-job limit.
class PhotosHeader extends StatelessWidget {
  const PhotosHeader({super.key, required this.title, this.count, this.max});

  final String title;
  final int? count;
  final int? max;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: t.titleMedium)),
        if (count != null && max != null)
          Text(
            s['photoCounter'].replaceAll('{n}', '$count').replaceAll('{max}', '$max'),
            key: const Key('photos-counter'),
            style: t.titleSmall?.copyWith(color: z.muted, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

/// Two-column grid of uploaded photos (refs 49-52). Tiles show the real
/// photo through its short-lived view URL. There is no delete badge: the Pro
/// API has no endpoint to delete an uploaded photo (reserve/confirm/view only).
class PhotoGrid extends StatelessWidget {
  const PhotoGrid({super.key, required this.photos, required this.viewUrl, required this.onOpen});

  final List<JobPhoto> photos;
  final Future<String> Function(JobPhoto photo) viewUrl;
  final ValueChanged<JobPhoto> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = ZSpace.sm;
        final side = (c.maxWidth - gap) / 2;
        final h = side * 0.78;
        Widget tile(JobPhoto p, {double? height}) => Semantics(
              button: true,
              label: s['a11yPhoto']
                  .replaceAll('{kind}', s['photoKind_${p.kind.name}'])
                  .replaceAll('{n}', '${photos.where((o) => o.kind == p.kind).toList().indexOf(p) + 1}'),
              child: GestureDetector(
                key: Key('photo-${p.id}'),
                onTap: () => onOpen(p),
                child: PhotoThumb(load: () => viewUrl(p), size: side, height: height ?? h, radius: 14),
              ),
            );
        // Mosaic of the references: the first photo spans two rows, the next
        // two are stacked beside it; further photos continue as a plain grid.
        final mosaic = photos.length >= 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            if (mosaic) ...[
              tile(photos[0], height: h * 2 + gap),
              Column(children: [tile(photos[1]), const SizedBox(height: gap), tile(photos[2])]),
            ],
            for (final p in photos.skip(mosaic ? 3 : 0)) tile(p),
          ],
        );
      },
    );
  }
}
