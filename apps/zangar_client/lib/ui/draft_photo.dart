import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/thread_controller.dart';
import 'strings.dart';

/// A photo attached to a message that is not sent yet (thread composer and new support request): the local preview,
/// progress while uploading, an honest retry after a failure, and always a way to remove it: the × button, or with
/// [tapRemoves] a tap on the photo itself (V3.1 171:305903 draws no button).
class DraftPhotoThumb extends StatelessWidget {
  const DraftPhotoThumb({super.key, required this.photo, required this.imageKey, required this.retryKey, required this.removeKey, required this.onRetry, required this.onRemove, this.tapRemoves = false});

  final ThreadDraftPhoto photo;
  final Key imageKey;
  final Key retryKey;
  final Key removeKey;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  /// No × over the photo; a failed upload keeps it, as a tap there retries.
  final bool tapRemoves;

  static const _side = 88.0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final scrim = Theme.of(context).colorScheme.scrim.withValues(alpha: 0.45);
    return SizedBox.square(
      dimension: _side,
      child: Stack(fit: StackFit.expand, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(z.radiusControl),
          child: ColoredBox(
            color: z.surfaceAlt,
            child: Image.memory(photo.bytes, key: imageKey, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: z.inkMuted)),
          ),
        ),
        if (photo.state == ThreadPhotoState.uploading)
          ColoredBox(
            color: scrim,
            child: Center(child: Text('${(photo.progress * 100).toInt()}%', key: Key('thread-photo-progress-${photo.localId}'), style: ZV31Text.label.copyWith(color: Colors.white))),
          ),
        if (photo.state == ThreadPhotoState.failed)
          Semantics(
            button: true,
            label: '${s['thPhotoFailed']} ${s['orHPhotoRetry']}',
            excludeSemantics: true,
            child: InkWell(key: retryKey, onTap: onRetry, child: ColoredBox(color: scrim, child: const Icon(Icons.refresh_rounded, color: Colors.white, size: 32))),
          ),
        if (tapRemoves && photo.state != ThreadPhotoState.failed)
          Semantics(
            button: true,
            label: s['delete'],
            excludeSemantics: true,
            child: InkWell(key: removeKey, onTap: onRemove),
          ),
        if (!tapRemoves || photo.state == ThreadPhotoState.failed) PositionedDirectional(
          top: 0,
          end: 0,
          child: Semantics(
            button: true,
            label: s['delete'],
            excludeSemantics: true,
            child: InkWell(
              key: removeKey,
              customBorder: const CircleBorder(),
              onTap: onRemove,
              // A 24dp mark inside a 48dp target.
              child: SizedBox.square(
                dimension: 48,
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.all(4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: z.surface, shape: BoxShape.circle),
                    child: ZV31Icon(ZV31Glyph.close, size: 16, color: z.ink),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
