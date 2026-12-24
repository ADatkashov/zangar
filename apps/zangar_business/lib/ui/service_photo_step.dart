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
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizPhotosTitle']),
        Text(s['wizPhotosLead'], style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        InkWell(
          key: const Key('wiz-photo-add'),
          borderRadius: BorderRadius.circular(18),
          onTap: photos.length >= maxPhotos ? null : onAdd,
          child: CustomPaint(
            painter: DashedBorderPainter(color: z.primary.withValues(alpha: .6), radius: 18),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.lg, horizontal: ZSpace.md),
              child: Column(
                children: [
                  Icon(Icons.add_photo_alternate_outlined, size: 40, color: z.primary),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['wizPhotosAddTitle'],
                    style: TextStyle(color: z.primary, fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                  const SizedBox(height: 2),
                  Text(s['wizPhotosAddHint'], textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: ZSpace.sm),
                  DecoratedBox(
                    decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(999)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 4),
                      child: Text(
                        '${s['wizPhotosSpec']} · ${s['wizPhotosMax'].replaceAll('{n}', '$maxPhotos')}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (photoError != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(
            photoError!,
            key: const Key('svc-photos-error'),
            style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
          ),
        ],
        if (photos.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          Text(
            s['wizPhotosChosen'].replaceAll('{n}', '${photos.length}').replaceAll('{max}', '$maxPhotos'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [for (var i = 0; i < photos.length; i++) _photoTile(context, i, s)],
          ),
        ],
        const SizedBox(height: ZSpace.md),
        wizardInfo(context, s['wizPhotosNote']),
      ],
    );
  }

  Widget _photoTile(BuildContext context, int i, Strings s) => Stack(
    key: Key('wiz-photo-$i'),
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          photos[i].bytes,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(width: 96, height: 96, child: Icon(Icons.image_outlined)),
        ),
      ),
      if (i == 0)
        Positioned(
          left: 6,
          bottom: 6,
          child: DecoratedBox(
            decoration: BoxDecoration(color: ZangarColors.of(context).primary, borderRadius: BorderRadius.circular(8)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                s['wizPhotoMain'],
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      Positioned(
        right: 2,
        top: 2,
        child: InkWell(
          key: Key('wiz-photo-remove-$i'),
          onTap: () => onRemove(i),
          child: Tooltip(
            message: s['svcPhotosRemove'],
            child: const CircleAvatar(radius: 12, backgroundColor: Colors.white, child: Icon(Icons.close, size: 16)),
          ),
        ),
      ),
    ],
  );
}
