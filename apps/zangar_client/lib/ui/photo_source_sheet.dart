import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountGlyph;
import '../checkout/photo_io.dart' show PhotoSource;

/// Asks where a new photo comes from; null when the sheet is dismissed.
Future<PhotoSource?> pickPhotoSource(
  BuildContext context, {
  required String galleryKey,
  required String galleryLabel,
  required String cameraKey,
  required String cameraLabel,
}) => showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        Widget row(String key, IconData icon, String label, PhotoSource source) => ZV31ListRow(
              key: Key(key),
              leading: AccountGlyph(icon: icon, color: ZV31.of(ctx).ink),
              title: label,
              onTap: () => Navigator.pop(ctx, source),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              row(galleryKey, Icons.photo_library_outlined, galleryLabel, PhotoSource.gallery),
              row(cameraKey, Icons.photo_camera_outlined, cameraLabel, PhotoSource.camera),
            ]),
          ),
        );
      },
    );
