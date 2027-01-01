import 'package:material_ui/material_ui.dart';

import '../checkout/photo_io.dart' show PhotoSource;
import '../ui/strings.dart';

Future<PhotoSource?> chooseSupportPhotoSource(BuildContext context) {
  final s = Strings.of(context);
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('support-photo-gallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(s['thPhotoFromGallery']),
            onTap: () => Navigator.pop(sheetContext, PhotoSource.gallery),
          ),
          ListTile(
            key: const Key('support-photo-camera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(s['thPhotoFromCamera']),
            onTap: () => Navigator.pop(sheetContext, PhotoSource.camera),
          ),
        ],
      ),
    ),
  );
}
