import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/draft_photo.dart';
import '../ui/photo_source_sheet.dart';
import '../ui/strings.dart';
import 'thread_controller.dart';
import 'threads_api.dart';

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
    // 127:104020 (dispute) draws the photo button, 127:104559 (support) does not and fills the field instead.
    final support = ctl.ref is SupportThreadRef;
    Future<void> attach() async {
      final from = await pickPhotoSource(context,
          galleryKey: 'thread-photo-gallery', galleryLabel: s['thPhotoFromGallery'], cameraKey: 'thread-photo-camera', cameraLabel: s['thPhotoFromCamera']);
      if (from != null) await ctl.addPhoto(from);
    }
    final composer = ZV31Composer(
      soft: true,
      controller: text,
      hint: s[support ? 'thSupportHint' : 'thWriteHint'],
      sendLabel: s['thSend'],
      inputKey: const Key('thread-input'),
      sendKey: const Key('thread-send'),
      maxLength: maxThreadBody,
      errorText: validationError ?? (ctl.notice == null ? null : s[ctl.notice!]),
      sending: ctl.sending,
      onChanged: (_) => onChanged(),
      onSend: onSend,
      leading: [
        if (!support) IconButton(key: const Key('thread-attach'), tooltip: s['thAttach'], onPressed: ctl.sending ? null : attach, icon: Icon(Icons.image_outlined, color: z.ink)),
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
    if (!support) return composer;
    final theme = Theme.of(context);
    final flat = OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide.none);
    return Theme(
      data: theme.copyWith(inputDecorationTheme: theme.inputDecorationTheme.copyWith(filled: true, fillColor: z.surfaceAlt, border: flat, enabledBorder: flat)),
      child: composer,
    );
  }
}
