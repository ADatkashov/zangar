import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// Tinted banner with a camera badge: what to photograph before an upload (refs 46/52).
class PhotoHint extends StatelessWidget {
  const PhotoHint({super.key, required this.kind});
  final PhotoKind kind;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final before = kind == PhotoKind.before;
    return _Banner(
      title: s[before ? 'photoHintBeforeTitle' : 'photoHintAfterTitle'],
      body: s[before ? 'photoHintBeforeBody' : 'photoHintAfterBody'],
    );
  }
}

/// Ref 50 banner shown while the upload queue is on screen.
class PhotoUploadingHint extends StatelessWidget {
  const PhotoUploadingHint({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return _Banner(
      key: const Key('photo-uploading-hint'),
      title: s['photoUploadingTitle'],
      body: s['photoUploadingBody'],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: z.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.7),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.photo_camera_outlined, color: z.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: TextStyle(fontSize: 13.5, color: z.ink, height: 1.3)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
