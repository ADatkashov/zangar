import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 source sheet: the kind's name, the camera first, then the gallery.
Future<PhotoSource?> showPhotoSourceSheet(BuildContext context, PhotoKind kind) {
  final s = Strings.of(context);
  return showModalBottomSheet<PhotoSource>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => ProV31(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ZV31SheetHeader(title: s['photoSheet_${kind.name}'], closeLabel: s['close']),
              FilledButton.icon(
                key: const Key('photo-camera'),
                onPressed: () => Navigator.pop(sheet, PhotoSource.camera),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                icon: const Icon(Icons.photo_camera_outlined, size: 20),
                label: Text(s['photoOpenCamera'], textAlign: TextAlign.center),
              ),
              OutlinedButton.icon(
                key: const Key('photo-gallery'),
                onPressed: () => Navigator.pop(sheet, PhotoSource.gallery),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                icon: const Icon(Icons.image_outlined, size: 20),
                label: Text(s['photoPickShort'], textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// V3.1 «Снять»: the tile at the end of a photo row.
class PhotoAddTile extends StatelessWidget {
  const PhotoAddTile({super.key, required this.side, required this.onTap});

  final double side;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final label = Strings.of(context)['photoShoot'];
    return Semantics(
      container: true, // merged with the row, the Android node spanned the screen and a tap on it missed the tile
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: z.surfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: z.controlBorder),
        ),
        child: InkWell(
          key: const Key('photo-add-tile'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: side, maxWidth: side, minHeight: side),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                Icon(Icons.photo_camera_outlined, color: z.primary, size: 20),
                Text(label, textAlign: TextAlign.center, style: ZV31Text.captionStrong.copyWith(color: z.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
