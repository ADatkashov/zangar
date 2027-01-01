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
    final z = ZV31.of(context);
    Widget source(String key, String label, IconData icon, PhotoSource from) => IconButton(
          key: Key(key),
          tooltip: s[label],
          onPressed: ctl.sending ? null : () => ctl.addPhoto(from),
          icon: Icon(icon, color: z.ink),
        );
    return ZV31Composer(
      soft: true,
      controller: text,
      hint: s['thWriteHint'],
      sendLabel: s['thSend'],
      inputKey: const Key('thread-input'),
      sendKey: const Key('thread-send'),
      maxLength: maxThreadBody,
      errorText: validationError ?? (ctl.notice == null ? null : s[ctl.notice!]),
      sending: ctl.sending,
      onChanged: (_) => onChanged(),
      onSend: onSend,
      leading: [
        source('thread-photo-camera', 'thPhotoFromCamera', Icons.photo_camera_outlined, PhotoSource.camera),
        source('thread-photo-gallery', 'thPhotoFromGallery', Icons.photo_library_outlined, PhotoSource.gallery),
      ],
      above: ctl.photos.isEmpty
          ? null
          : Wrap(spacing: 8, runSpacing: 8, children: [for (final p in ctl.photos) _DraftThumb(photo: p, ctl: ctl)]),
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
