import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_field.dart';
import 'service_photos.dart';
import 'strings.dart';

import 'service_wizard_layout.dart';

class ServicePhotoStep extends StatelessWidget {
  const ServicePhotoStep({
    super.key,
    required this.photos,
    required this.photoError,
    required this.maxPhotos,
    required this.onAdd,
    required this.onRemove,
  });
  final List<PickedServicePhoto> photos;
  final String? photoError;
  final int maxPhotos;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizPhotosTitle']),
        LayoutBuilder(
          builder: (context, box) {
            final side = (box.maxWidth - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < photos.length; i++) _photoTile(context, i, s, side),
                if (photos.length < maxPhotos) _addTile(context, s, z, side),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if (photoError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(photoError!, key: const Key('svc-photos-error'), style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
          ),
        wizardInfo(context, s['wizPhotoFormats']),
      ],
    );
  }

  Widget _addTile(BuildContext context, Strings s, ZV31 z, double side) => InkWell(
    key: const Key('wiz-photo-add'),
    borderRadius: BorderRadius.circular(z.radiusControl),
    onTap: onAdd,
    child: Container(
      width: side,
      constraints: BoxConstraints(minHeight: side * .87),
      decoration: BoxDecoration(border: Border.all(color: z.controlBorder), borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add, color: z.primary),
          Text(s['svcAddonAddShort'], textAlign: TextAlign.center, style: ZV31Text.captionStrong.copyWith(color: z.primary)),
        ],
      ),
    ),
  );

  Widget _photoTile(BuildContext context, int i, Strings s, double side) => Stack(
    key: Key('wiz-photo-$i'),
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(ZV31.of(context).radiusControl),
        child: Image.memory(
          photos[i].bytes,
          width: side,
          height: side * .87,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => SizedBox(width: side, height: side * .87, child: const Icon(Icons.image_outlined)),
        ),
      ),
      if (i == 0) Positioned(left: 6, bottom: 6, child: MainPhotoBadge(label: s['wizPhotoMain'])),
      Positioned(
        right: 4,
        top: 4,
        child: RemovePhotoButton(key: Key('wiz-photo-remove-$i'), tooltip: s['svcPhotosRemove'], onTap: () => onRemove(i)),
      ),
    ],
  );
}
