import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'photo_grid.dart';
import 'strings.dart';

/// One in-flight or failed upload as the queue shows it (ref 50). Built from
/// the real upload state of the photo section; nothing here is invented.
class UploadQueueItem {
  const UploadQueueItem({
    required this.id,
    required this.kindKey,
    required this.bytes,
    required this.progress,
    required this.onRetry,
    required this.onDrop,
    this.errorKey,
  });

  final int id;
  final String kindKey;
  final Uint8List bytes;

  /// 0..1 progress of the byte transfer (0 until the first progress event).
  final double progress;

  /// Set when the upload failed: the localized message key.
  final String? errorKey;
  final VoidCallback onRetry;
  final VoidCallback onDrop;

  bool get failed => errorKey != null;
}

String formatMegabytes(int bytes, Strings s) {
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1).replaceAll('.', s['decimalSep'])} ${s['unitMb']}';
}

/// Upload queue (ref 50): overall "Загружено N из M" with a percent bar and a
/// row per pending photo with thumbnail, size, status and retry/cancel.
/// The reference's file names and time estimate are not available (the picker
/// returns bytes only), so they are omitted rather than faked.
class UploadQueue extends StatelessWidget {
  const UploadQueue({
    super.key,
    required this.items,
    required this.uploaded,
    required this.uploadedBytes,
    this.done = const [],
  });

  /// Rows of already confirmed photos (dedicated screen), shown above the pending ones.
  final List<Widget> done;

  final List<UploadQueueItem> items;

  /// Photos of this list already confirmed by the server, and their total size.
  final int uploaded;
  final int uploadedBytes;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final total = uploaded + items.length;
    final inFlight = items.fold<double>(
      0,
      (a, i) => a + (i.failed ? 0 : i.progress),
    );
    final fraction = total == 0
        ? 0.0
        : ((uploaded + inFlight) / total).clamp(0.0, 1.0);
    final allBytes =
        uploadedBytes + items.fold<int>(0, (a, i) => a + i.bytes.length);
    final sentBytes =
        uploadedBytes +
        items.fold<double>(
          0,
          (a, i) => a + i.bytes.length * (i.failed ? 0 : i.progress),
        );
    return Column(
      key: const Key('upload-queue'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s['photoQueueCount']
                    .replaceAll('{n}', '$uploaded')
                    .replaceAll('{total}', '$total'),
                key: const Key('upload-queue-count'),
                style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${(fraction * 100).round()}%',
              key: const Key('upload-queue-percent'),
              style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            key: const Key('upload-queue-bar'),
            value: fraction,
            minHeight: 8,
            backgroundColor: z.skeleton,
            color: z.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${formatMegabytes(sentBytes.round(), s)} ${s['photoQueueOf']} ${formatMegabytes(allBytes, s)}',
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
        const SizedBox(height: ZSpace.sm),
        for (final row in done)
          Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: row),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: _Row(item: i),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item});
  final UploadQueueItem item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final failed = item.failed;
    return ZCard(
      key: Key('upload-${item.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  item.bytes,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  semanticLabel: newPhotoLabel(s, item.kindKey),
                  errorBuilder: (_, _, _) =>
                      const SizedBox(width: 56, height: 56),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['photoKind_${item.kindKey}'],
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      formatMegabytes(item.bytes.length, s),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
              if (failed)
                Icon(Icons.error_outline, color: z.danger, size: 22)
              else
                Text(
                  item.progress == 0
                      ? s['photoUploading']
                      : s['photoUploadingPct'].replaceAll(
                          '{p}',
                          '${(item.progress * 100).round()}',
                        ),
                  style: t.bodyMedium?.copyWith(
                    color: z.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (!failed)
                IconButton(
                  key: Key('upload-cancel-${item.id}'),
                  tooltip: s['photoCancel'],
                  onPressed: item.onDrop,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          if (!failed)
            LinearProgressIndicator(
              key: Key('upload-progress-${item.id}'),
              value: item.progress == 0 ? null : item.progress,
            )
          else ...[
            Semantics(
              liveRegion: true,
              child: Text(
                s[item.errorKey!],
                key: Key('upload-error-${item.id}'),
                style: t.bodyMedium?.copyWith(
                  color: z.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Row(
              children: [
                TextButton(
                  key: Key('upload-retry-${item.id}'),
                  onPressed: item.onRetry,
                  child: Text(s['retry']),
                ),
                TextButton(
                  key: Key('upload-drop-${item.id}'),
                  onPressed: item.onDrop,
                  child: Text(s['photoDrop']),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Ref 50 row of a photo the server already confirmed: thumbnail, size, «Загружено».
class UploadedRow extends StatelessWidget {
  const UploadedRow({super.key, required this.thumbnail, required this.sizeBytes});
  final Widget thumbnail;
  final int sizeBytes;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(width: 56, height: 56, child: thumbnail),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(formatMegabytes(sizeBytes, s), style: t.bodyMedium),
          ),
          Icon(Icons.check_circle, color: z.primary, size: 20),
          const SizedBox(width: 6),
          Text(
            s['photoUploaded'],
            style: t.bodyMedium?.copyWith(color: z.primary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
