import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
            painter: _DashedBorderPainter(color: z.primary.withValues(alpha: .6), radius: 18),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.lg, horizontal: ZSpace.md),
              child: Column(
                children: [
                  Icon(Icons.add_photo_alternate_outlined, size: 40, color: z.primary),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['svcPhotosAdd'],
                    style: TextStyle(color: z.primary, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(s['wizPhotosAddHint'], textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    s['wizPhotosSpec'],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted),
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
            '${s['wizPhotosUploaded'].replaceAll('{n}', '${photos.length}')} / $maxPhotos',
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

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, (d + 7).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
