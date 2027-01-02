import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'photo_grid.dart';
import 'strings.dart';

/// One in-flight or failed upload. Built from the real upload state of the photo section; nothing here is invented.
class UploadQueueItem {
  const UploadQueueItem({
    required this.id,
    required this.kindKey,
    required this.bytes,
    required this.onRetry,
    required this.onDrop,
    this.errorKey,
  });

  final int id;
  final String kindKey;
  final Uint8List bytes;

  /// Set when the upload failed: the localized message key.
  final String? errorKey;
  final VoidCallback onRetry;
  final VoidCallback onDrop;

  bool get failed => errorKey != null;
}

/// V3.1 pending photo: the picture with its «Загрузка» or «Ошибка» tag. Leaving the screen cancels it.
class UploadTile extends StatelessWidget {
  const UploadTile({super.key, required this.item, required this.side});

  final UploadQueueItem item;
  final double side;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final (bg, fg) = item.failed ? (z.dangerBg, z.dangerFg) : (z.surfaceAlt, z.inkMuted);
    return SizedBox(
      key: Key('upload-${item.id}'),
      width: side,
      height: side,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              item.bytes,
              fit: BoxFit.cover,
              cacheWidth: 360,
              semanticLabel: newPhotoLabel(s, item.kindKey),
              errorBuilder: (_, _, _) => ColoredBox(color: z.surfaceAlt),
            ),
            Positioned(
              left: 4,
              right: 4,
              bottom: 4,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        if (item.failed) Icon(Icons.error_outline, size: 14, color: fg),
                        Text(s[item.failed ? 'photoTagFailed' : 'photoTagUploading'], style: ZV31Text.microStrong.copyWith(color: fg)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the pictures above are doing: one line while they are on their way, one box for each that did not make it.
class UploadQueue extends StatelessWidget {
  const UploadQueue({super.key, required this.items});

  final List<UploadQueueItem> items;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final pending = items.where((i) => !i.failed).toList();
    return Column(
      key: const Key('upload-queue'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (pending.isNotEmpty)
          Container(
            key: const Key('photo-uploading-hint'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Icon(Icons.upload_outlined, size: 18, color: z.primary),
                Expanded(child: Text(s['photoUploadingNotice'], style: ZV31Text.captionStrong.copyWith(color: z.ink))),
              ],
            ),
          ),
        for (final item in items)
          if (item.failed)
            // Frame 127:203228 says it in place, without a dialog; the region is announced when it appears.
            Semantics(container: true, liveRegion: true, child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              decoration: BoxDecoration(color: z.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Icon(Icons.error_outline, size: 20, color: z.dangerFg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['photoSendFailed'], style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
                        Text(s[item.errorKey!], key: Key('upload-error-${item.id}'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(key: Key('upload-retry-${item.id}'), onPressed: item.onRetry, child: Text(s['retry'])),
                            TextButton(key: Key('upload-drop-${item.id}'), onPressed: item.onDrop, child: Text(s['photoDrop'])),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}
