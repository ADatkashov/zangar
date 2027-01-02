import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'beauty_media.dart';

/// Photos of one service: a three-column grid with remove, and add below.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.api, required this.service, this.media = const BeautyMedia()});
  final BeautyApi api;
  final SalonService service;
  final BeautyMedia media;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  int _revision = 0;
  bool _busy = false;

  Future<void> _change(Future<Object?> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) {
      setState(() {
        _busy = false;
        _revision++;
      });
    }
  }

  Future<void> _remove(GalleryImage image) async {
    final s = BeautyStrings.of(context);
    if (!await beautyConfirm(context, title: s['removePhoto'], body: widget.service.title, action: s['delete'])) return;
    if (mounted) await _change(() => beautyRun(context, () => widget.api.removeGalleryImage(widget.service.id, image.id)));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return BeautyPage(
      title: s['photos'],
      subtitle: widget.service.title,
      bottom: FilledButton.icon(
        key: const Key('add-photo'),
        onPressed: _busy
            ? null
            : () => _change(() => widget.media.addImage(context, widget.api, ImageTarget.gallery(widget.service.id))),
        icon: _busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const ZV31Icon(ZV31Glyph.upload, size: 20),
        label: Text(s['addPhoto']),
      ),
      body: BeautyLoad<List<GalleryImage>>(
        key: ValueKey(_revision),
        load: () => widget.api.gallery(widget.service.id),
        builder: (context, images, _) => ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 16), children: [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (final image in images.where((i) => i.available))
                ClipRRect(
                  borderRadius: BorderRadius.circular(z.radiusMedia),
                  child: Stack(fit: StackFit.expand, children: [
                    ColoredBox(color: z.surfaceAlt),
                    Image.network(image.url,
                        fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: z.inkMuted)),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton.filledTonal(
                        key: Key('remove-photo-${image.id}'),
                        tooltip: s['delete'],
                        onPressed: _busy ? null : () => _remove(image),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(s['photoRules'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
      ),
    );
  }
}
