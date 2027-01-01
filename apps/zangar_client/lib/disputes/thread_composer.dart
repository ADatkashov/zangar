import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/photo_io.dart' show PhotoSource;
import '../ui/draft_photo.dart';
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
          : Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in ctl.photos)
                DraftPhotoThumb(
                  photo: p,
                  imageKey: Key('thread-draft-photo-${p.localId}'),
                  retryKey: Key('thread-photo-retry-${p.localId}'),
                  removeKey: Key('thread-photo-remove-${p.localId}'),
                  onRetry: () => ctl.retryPhoto(p),
                  onRemove: () => ctl.removePhoto(p),
                ),
            ]),
    );
  }
}
