import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'plural.dart';
import 'strings.dart';

class JobPhotoRow extends StatelessWidget {
  const JobPhotoRow({
    super.key,
    required this.photos,
    required this.kind,
    required this.onOpen,
    required this.thumbnail,
    this.compact = false,
  });
  final List<JobPhoto> photos;
  final PhotoKind kind;
  final ValueChanged<PhotoKind> onOpen;
  final Future<String?> Function(String) thumbnail;

  /// Inside the ref 33 photo card: no icon tile, and an empty kind reads «Добавить фото».
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = photos
        .where((p) => p.kind == kind && p.status == PhotoStatus.uploaded)
        .toList();
    final icon = switch (kind) {
      PhotoKind.before => Icons.photo_camera_outlined,
      PhotoKind.after => Icons.photo_library_outlined,
      PhotoKind.evidence => Icons.fact_check_outlined,
    };
    return InkWell(
      key: Key('photo-kind-${kind.name}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => onOpen(kind),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            if (!compact) ...[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ProPalette.tile(dark),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: z.primary, size: 24),
            ),
            const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s[compact && kind != PhotoKind.evidence ? (kind == PhotoKind.before ? 'photosBefore' : 'photosAfter') : 'photoKind_${kind.name}'],
                    style: TextStyle(
                      fontSize: compact ? 13 : 16,
                      fontWeight: compact ? FontWeight.w400 : FontWeight.w700,
                      color: compact ? z.muted : z.ink,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    compact && mine.isEmpty ? s['addPhotoLink'] : s.plural('photoCount', mine.length),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: compact ? FontWeight.w700 : FontWeight.w400,
                      color: compact ? (mine.isEmpty ? z.primary : z.ink) : z.muted,
                    ),
                  ),
                ],
              ),
            ),
            for (final p in mine.take(3)) ...[
              const SizedBox(width: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: FutureBuilder<String?>(
                  future: thumbnail(p.id),
                  builder: (context, snap) {
                    final url = snap.data;
                    if (url == null || url.isEmpty) {
                      return Container(
                        width: 36,
                        height: 36,
                        color: ProPalette.tile(dark),
                      );
                    }
                    return Semantics(
                      image: true,
                      label: s['a11yPhoto']
                          .replaceAll('{kind}', s['photoKind_${kind.name}'])
                          .replaceAll('{n}', '${mine.indexOf(p) + 1}'),
                      child: Image.network(
                        url,
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 36,
                          height: 36,
                          color: ProPalette.tile(dark),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: z.muted, size: 22),
          ],
        ),
      ),
    );
  }
}
