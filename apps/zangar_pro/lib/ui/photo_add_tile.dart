import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/photo_io.dart';
import 'strings.dart';

/// Camera or gallery, asked when the add tile is tapped.
Future<PhotoSource?> showPhotoSourceSheet(BuildContext context) {
  final s = Strings.of(context);
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (key, icon, label, source) in [
            ('photo-camera', Icons.photo_camera_outlined, 'photoTakeShort', PhotoSource.camera),
            ('photo-gallery', Icons.photo_library_outlined, 'photoPickShort', PhotoSource.gallery),
          ])
            ListTile(
              key: Key(key),
              leading: Icon(icon),
              title: Text(s[label]),
              onTap: () => Navigator.pop(sheet, source),
            ),
        ],
      ),
    ),
  );
}

/// Dashed "Добавить фото (до N фотографий)" tile under the photo grid (ref 52).
class PhotoAddTile extends StatelessWidget {
  const PhotoAddTile({super.key, required this.max, required this.onTap});

  final int max;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Semantics(
      button: true,
      label: s['photoAddTile'],
      child: CustomPaint(
        painter: _Dashed(z.primary.withValues(alpha: 0.5)),
        child: InkWell(
          key: const Key('photo-add-tile'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              children: [
                Icon(Icons.photo_camera_outlined, color: z.primary, size: 34),
                const SizedBox(height: 6),
                Text(
                  s['photoAddTile'],
                  style: t.titleSmall?.copyWith(
                    color: z.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  s['photoAddTileHint'].replaceAll('{max}', '$max'),
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashed extends CustomPainter {
  _Dashed(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    for (final PathMetric m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}
