import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/photo_io.dart' show PhotoSource;
import '../ui/strings.dart';
import 'support_center.dart';
import 'support_layout.dart';

Future<SupportCategory?> chooseSupportCategory(BuildContext context, SupportCategory selected) {
  final s = Strings.of(context);
  return showModalBottomSheet<SupportCategory>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final u = sheetContext.hpx;
      final c = ZHomeColors.of(sheetContext);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final cat in SupportCategory.values)
              InkWell(
                key: Key('support-cat-${cat.name}'),
                onTap: () => Navigator.of(sheetContext).pop(cat),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(26)),
                  child: Row(
                    children: [
                      Icon(supportCategoryIcon(cat), size: u(44), color: c.accent),
                      SizedBox(width: u(20)),
                      Expanded(
                        child: Text(
                          supportCategoryLabel(s, cat),
                          style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink),
                        ),
                      ),
                      if (cat == selected) Icon(Icons.check_rounded, size: u(40), color: c.accent),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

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
