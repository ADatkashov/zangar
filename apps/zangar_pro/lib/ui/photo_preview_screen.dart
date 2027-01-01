import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photo_grid.dart';
import 'pro_navigation.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Предпросмотр» before uploading. Several picked photos page with arrows or swipes, with a thumbnail strip.
/// Pops the photos to upload; an empty list asks for another shot (the single photo was turned down); leaving the
/// screen or dropping every one of several photos pops nothing.
class PhotoPreviewScreen extends StatefulWidget {
  const PhotoPreviewScreen({super.key, required this.photos, required this.kind, this.source = PhotoSource.camera});

  final PhotoSource source;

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
    if (_photos.length == 1) return Navigator.pop(context, widget.photos.length == 1 ? <PickedPhoto>[] : null);
    setState(() => _photos.removeAt(_index));
    _show(_index < _photos.length ? _index : _photos.length - 1);
  }

  @override
  Widget build(BuildContext context) => ProV31(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final many = _photos.length > 1;
    final second = many ? 'photoDelete' : (widget.source == PhotoSource.camera ? 'photoRetake' : 'photoPickOther');
    return Scaffold(
      appBar: proSubAppBar(context, s['photoPreviewTitle'], centered: true),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (many)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    s['photoPosition'].replaceAll('{n}', '${_index + 1}').replaceAll('{max}', '${_photos.length}'),
                    key: const Key('photo-position'),
                    textAlign: TextAlign.center,
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                ),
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
                            child: Text(s['photoBadType'], style: ZV31Text.caption.copyWith(color: z.dangerFg)),
                          ),
                        ),
                      ),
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
              FilledButton(
                key: const Key('photo-send'),
                onPressed: () => Navigator.pop(context, _photos),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                child: Text(s['photoSendOne'], textAlign: TextAlign.center),
              ),
              const SizedBox(height: ZSpace.xs),
              TextButton(
                key: const Key('photo-discard'),
                onPressed: _discard,
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: Text(s[second], textAlign: TextAlign.center),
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
