import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/photo_io.dart' show PhotoSource;
import '../ui/strings.dart';
import 'thread_controller.dart';

class ThreadComposer extends StatelessWidget {
  const ThreadComposer({
    super.key,
    required this.controller,
    required this.text,
    required this.validationError,
    required this.onChanged,
    required this.onSend,
  });

  final ThreadController controller;
  final TextEditingController text;
  final String? validationError;
  final VoidCallback onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final ctl = controller;
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final error =
        validationError ?? (ctl.notice == null ? null : s[ctl.notice!]);
    return Container(
      padding: EdgeInsets.fromLTRB(u(45), u(16), u(45), u(16)),
      decoration: BoxDecoration(
        color: c.navBar,
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ctl.photos.isNotEmpty) ...[
                Wrap(
                  spacing: u(14),
                  runSpacing: u(14),
                  children: [
                    for (final p in ctl.photos) _DraftThumb(photo: p, ctl: ctl),
                  ],
                ),
                SizedBox(height: u(16)),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    key: const Key('thread-photo-camera'),
                    tooltip: s['thPhotoFromCamera'],
                    onPressed: ctl.sending
                        ? null
                        : () => ctl.addPhoto(PhotoSource.camera),
                    icon: Icon(
                      Icons.photo_camera_outlined,
                      color: c.accent,
                      size: u(52),
                    ),
                  ),
                  IconButton(
                    key: const Key('thread-photo-gallery'),
                    tooltip: s['thPhotoFromGallery'],
                    onPressed: ctl.sending
                        ? null
                        : () => ctl.addPhoto(PhotoSource.gallery),
                    icon: Icon(
                      Icons.photo_library_outlined,
                      color: c.accent,
                      size: u(52),
                    ),
                  ),
                  SizedBox(width: u(8)),
                  Expanded(
                    child: TextField(
                      key: const Key('thread-input'),
                      controller: text,
                      maxLength: maxThreadBody,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      style: zHomeText(size: u(30), color: c.ink),
                      decoration: InputDecoration(
                        hintText: s['thWriteHint'],
                        hintStyle: zHomeText(size: u(30), color: c.hint),
                        errorText: error,
                        filled: true,
                        fillColor: c.field,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(u(28)),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) => onChanged(),
                    ),
                  ),
                  SizedBox(width: u(14)),
                  IconButton.filled(
                    key: const Key('thread-send'),
                    tooltip: s['thSend'],
                    style: IconButton.styleFrom(
                      backgroundColor: ZV2.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ZV2.buttonRadius)),
                    ),
                    onPressed: ctl.sending ? null : onSend,
                    icon: ctl.sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 3))
                        : const Icon(Icons.arrow_forward_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One draft photo in the composer: the local preview while uploading, an honest retry when the upload
/// failed, and always a remove affordance (the reservation itself expires server-side when unused).
class _DraftThumb extends StatelessWidget {
  const _DraftThumb({required this.photo, required this.ctl});
  final ThreadDraftPhoto photo;
  final ThreadController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return SizedBox(
      width: u(140),
      height: u(140),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(24)),
            child: SizedBox(
              width: u(140),
              height: u(140),
              child: ColoredBox(
                color: c.tile,
                child: Image.memory(
                  photo.bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.image_outlined, color: c.hint, size: u(48)),
                ),
              ),
            ),
          ),
          if (photo.state == ThreadPhotoState.uploading)
            ColoredBox(
              color: Colors.black38,
              child: Center(
                child: Text(
                  '${(photo.progress * 100).toInt()}%',
                  key: Key('thread-photo-progress-${photo.localId}'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          if (photo.state == ThreadPhotoState.failed)
            Semantics(
              button: true,
              label: '${s['thPhotoFailed']} ${s['orHPhotoRetry']}',
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('thread-photo-retry-${photo.localId}'),
                onTap: () => ctl.retryPhoto(photo),
                child: ColoredBox(
                  color: Colors.black38,
                  child: Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: u(56),
                    ),
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Semantics(
              button: true,
              label: s['orCancelKeep'],
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('thread-photo-remove-${photo.localId}'),
                onTap: () => ctl.removePhoto(photo),
                child: Container(
                  width: u(56),
                  height: u(56),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black54,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: u(36),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
