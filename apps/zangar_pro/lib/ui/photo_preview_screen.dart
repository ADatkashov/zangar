import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photo_grid.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// Ref 49: full-screen preview before uploading. Several picked photos page with
/// arrows or swipes, with a counter and a thumbnail strip; [Удалить] drops the
/// shown one. Pops the photos to upload (empty when all were dropped).
class PhotoPreviewScreen extends StatefulWidget {
  const PhotoPreviewScreen({super.key, required this.photos, required this.kind});

  final List<PickedPhoto> photos;
  final PhotoKind kind;

  @override
  State<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends State<PhotoPreviewScreen> {
  late final _photos = [...widget.photos];
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _show(int i) {
    setState(() => _index = i);
    if (_pages.hasClients) _pages.jumpToPage(i);
  }

  void _discard() {
    if (_photos.length == 1) return Navigator.pop(context, <PickedPhoto>[]);
    setState(() => _photos.removeAt(_index));
    _show(_index < _photos.length ? _index : _photos.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final many = _photos.length > 1;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s['photoPreviewTitle'],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (many)
              Semantics(
                liveRegion: true,
                child: Text(
                  s['photoPosition'].replaceAll('{n}', '${_index + 1}').replaceAll('{max}', '${_photos.length}'),
                  key: const Key('photo-position'),
                  maxLines: 1,
                  style: TextStyle(fontSize: 13, color: z.muted),
                ),
              ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        controller: _pages,
                        itemCount: _photos.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (_, i) => Image.memory(
                          _photos[i].bytes,
                          key: i == _index ? const Key('photo-preview') : null,
                          fit: BoxFit.cover,
                          semanticLabel: newPhotoLabel(s, widget.kind.name),
                          errorBuilder: (_, _, _) => Center(
                            child: Text(s['photoBadType'], style: t.bodyMedium?.copyWith(color: z.danger)),
                          ),
                        ),
                      ),
                      Positioned(top: 12, left: 12, child: _KindPill(widget.kind)),
                      if (_index > 0) _arrow(const Key('photo-previous'), Alignment.centerLeft, Icons.chevron_left, s['photoPrevious'], _index - 1),
                      if (_index < _photos.length - 1) _arrow(const Key('photo-next'), Alignment.centerRight, Icons.chevron_right, s['photoNext'], _index + 1),
                    ],
                  ),
                ),
              ),
              if (many) ...[
                const SizedBox(height: ZSpace.sm),
                _Strip(photos: _photos, selected: _index, onSelect: _show),
              ],
              const SizedBox(height: ZSpace.md),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const Key('photo-discard'),
                      onPressed: _discard,
                      icon: const Icon(Icons.delete_outline, size: 20),
                      label: Text(s['photoDelete']),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        backgroundColor: ProPalette.tile(dark),
                        foregroundColor: z.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        textStyle: t.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    flex: 3,
                    child: FilledButton.icon(
                      key: const Key('photo-send'),
                      onPressed: () => Navigator.pop(context, _photos),
                      icon: const Icon(Icons.check, size: 20),
                      label: Text(s['photoUse'], maxLines: 1, overflow: TextOverflow.ellipsis),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        backgroundColor: ProPalette.action,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        textStyle: t.labelLarge?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrow(Key key, Alignment side, IconData icon, String tooltip, int target) => Align(
    alignment: side,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: () => _show(target),
        icon: Icon(icon, color: Colors.white, size: 26),
        style: IconButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: const Color(0x99000000)),
      ),
    ),
  );
}

class _KindPill extends StatelessWidget {
  const _KindPill(this.kind);
  final PhotoKind kind;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: ProPalette.action, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check, color: Colors.white, size: 14),
        const SizedBox(width: 4),
        Text(
          Strings.of(context)['photoBadge_${kind.name}'],
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _Strip extends StatelessWidget {
  const _Strip({required this.photos, required this.selected, required this.onSelect});
  final List<PickedPhoto> photos;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return SizedBox(
      height: 66,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Semantics(
          button: true,
          selected: i == selected,
          label: s['photoPosition'].replaceAll('{n}', '${i + 1}').replaceAll('{max}', '${photos.length}'),
          child: InkWell(
            key: Key('photo-strip-$i'),
            onTap: () => onSelect(i),
            child: Container(
              width: 66,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: i == selected ? z.primary : Colors.transparent, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(photos[i].bytes, fit: BoxFit.cover, cacheWidth: 216, excludeFromSemantics: true),
                    if (i == selected)
                      Positioned(top: 4, right: 4, child: Icon(Icons.check_circle, size: 18, color: z.primary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
