import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/thread_controller.dart';
import '../ui/strings.dart';

class SupportPhotoPicker extends StatelessWidget {
  const SupportPhotoPicker({super.key, required this.photos, required this.onAdd, required this.onRetry, required this.onRemove});

  final List<ThreadDraftPhoto> photos;
  final VoidCallback? onAdd;
  final ValueChanged<ThreadDraftPhoto>? onRetry;
  final ValueChanged<ThreadDraftPhoto>? onRemove;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    return Wrap(
      spacing: u(18),
      runSpacing: u(18),
      children: [
        for (var i = 0; i < photos.length; i++) _draftThumb(context, i),
        if (photos.length < maxThreadPhotos)
          Semantics(
            button: true,
            label: s['thAttach'],
            child: InkWell(
              key: const Key('support-add-photo'),
              borderRadius: BorderRadius.circular(u(28)),
              onTap: onAdd,
              child: Container(
                width: u(150),
                // Grows with large system text instead of clipping the label.
                constraints: BoxConstraints(minHeight: u(150)),
                padding: EdgeInsets.symmetric(vertical: u(8)),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(u(28)),
                  border: Border.all(color: c.accent.withValues(alpha: 0.45), width: 1.6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.image_outlined, size: u(52), color: c.accent),
                    SizedBox(height: u(8)),
                    Text(
                      s['supportAddFile'],
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(24), weight: FontWeight.w600, color: c.accent, height: 1.2),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _draftThumb(BuildContext context, int i) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final p = photos[i];
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(u(28)),
          child: Image.memory(p.bytes, width: u(150), height: u(150), fit: BoxFit.cover, key: Key('support-draft-photo-$i')),
        ),
        if (p.state == ThreadPhotoState.uploading)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black38,
              child: Center(
                child: SizedBox(
                  width: u(44),
                  height: u(44),
                  child: const CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                ),
              ),
            ),
          ),
        if (p.state == ThreadPhotoState.failed)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(u(28))),
              child: IconButton(
                key: Key('support-draft-retry-$i'),
                icon: Icon(Icons.refresh_rounded, size: u(48), color: Colors.white),
                onPressed: onRetry == null ? null : () => onRetry!(p),
              ),
            ),
          ),
        Positioned(
          top: u(10),
          right: u(10),
          child: Semantics(
            button: true,
            label: Strings.of(context)['delete'],
            child: InkWell(
              key: Key('support-draft-remove-$i'),
              customBorder: const CircleBorder(),
              onTap: onRemove == null ? null : () => onRemove!(p),
              child: Container(
                width: u(52),
                height: u(52),
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                child: Icon(Icons.close_rounded, size: u(32), color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
