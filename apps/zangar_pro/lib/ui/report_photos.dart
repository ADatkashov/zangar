import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'plural.dart';
import 'strings.dart';

/// One before/after photo group of refs 53/54: a label pill, the first uploaded
/// photo of the group when the server hands out a view URL (an icon tile
/// otherwise - the photo list itself is metadata only) and a count badge.
Widget reportPhotoGroup(
  BuildContext context,
  Strings s,
  String label,
  int count,
  Future<String?> url, {
  bool captionOnPhoto = false,
  double height = 104,
}) {
  final z = ZangarColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  Widget placeholder() => Center(
    child: Icon(Icons.photo_library_outlined, color: z.primary, size: 34),
  );
  return Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!captionOnPhoto) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(999),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: z.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: height,
            color: ProPalette.tile(dark),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<String?>(
                  future: url,
                  builder: (context, snap) {
                    final u = snap.data;
                    if (u == null || u.isEmpty) return placeholder();
                    return Semantics(
                      image: true,
                      label: s['a11yPhoto']
                          .replaceAll('{kind}', label)
                          .replaceAll('{n}', '1'),
                      child: Image.network(
                        u,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => placeholder(),
                      ),
                    );
                  },
                ),
                if (captionOnPhoto)
                  Positioned(
                    left: 6,
                    right: 6,
                    bottom: 6,
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ProPalette.tile(dark),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: z.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (count > 0)
                  Positioned(
                    right: 6,
                    top: captionOnPhoto ? 6 : null,
                    bottom: captionOnPhoto ? null : 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            color: Colors.white,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s.plural('photoCount', count),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
