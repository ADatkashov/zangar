import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Top bar: back arrow, title, outlined heart (filled when favourite) and share.
class ZServiceDetailsHeader extends StatelessWidget {
  const ZServiceDetailsHeader({
    super.key,
    required this.title,
    required this.favorite,
    required this.onBack,
    required this.onFavorite,
    required this.onShare,
    this.backLabel = 'Back',
    this.favoriteLabel = 'Favourite',
    this.shareLabel = 'Share',
  });
  final String title;
  final bool favorite;
  final VoidCallback onBack;
  final VoidCallback? onFavorite;
  final VoidCallback? onShare;
  final String backLabel, favoriteLabel, shareLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    Widget action(Key key, IconData icon, Color color, String label, VoidCallback? onTap, {bool? toggled}) => Semantics(
      button: true,
      toggled: toggled,
      label: label,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: u(44),
        child: SizedBox(
          width: u(84),
          height: u(84),
          child: Icon(icon, size: u(46), color: color),
        ),
      ),
    );
    return Container(
      color: c.page,
      padding: EdgeInsets.fromLTRB(u(20), u(14), u(20), u(14)),
      child: Row(
        children: [
          action(const Key('details-back'), Icons.arrow_back_rounded, c.ink, backLabel, onBack),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: u(10)),
              child: Text(
                title,
                textAlign: TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink, height: 1.2),
              ),
            ),
          ),
          action(
            const Key('details-favorite'),
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            favorite ? ZHomeColors.favorite : c.ink,
            favoriteLabel,
            onFavorite,
            toggled: favorite,
          ),
          action(const Key('details-share'), Icons.ios_share_rounded, c.ink, shareLabel, onShare),
        ],
      ),
    );
  }
}

/// Large swipeable photo gallery with a translucent "current/total" counter in the bottom-right corner (hidden for a single photo).
class ZServiceGallery extends StatefulWidget {
  const ZServiceGallery({super.key, required this.count, required this.imageBuilder, this.onPageChanged, this.placeholderLabel});
  final int count;
  final Widget Function(BuildContext context, int index) imageBuilder;
  final ValueChanged<int>? onPageChanged;
  final String? placeholderLabel;

  @override
  State<ZServiceGallery> createState() => _ZServiceGalleryState();
}

class _ZServiceGalleryState extends State<ZServiceGallery> {
  final _controller = PageController();
  int _page = 0;

  @override
  void didUpdateWidget(ZServiceGallery old) {
    super.didUpdateWidget(old);
    if (widget.count == 0) {
      _page = 0; // the PageView is gone while empty; a refill starts on the first photo
    } else if (_page >= widget.count) {
      _page = widget.count - 1;
      if (_controller.hasClients) _controller.jumpToPage(_page);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final radius = BorderRadius.circular(u(34));
    return AspectRatio(
      aspectRatio: 836 / 425,
      child: ClipRRect(
        borderRadius: radius,
        child: widget.count == 0
            ? DecoratedBox(
                key: const Key('gallery-empty'),
                decoration: BoxDecoration(
                  color: c.tile,
                  border: Border.all(color: c.cardBorder),
                  borderRadius: radius,
                ),
                child: Center(
                  child: Icon(Icons.image_outlined, size: u(96), color: c.accent.withValues(alpha: 0.5), semanticLabel: widget.placeholderLabel),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    key: const Key('gallery-pages'),
                    controller: _controller,
                    itemCount: widget.count,
                    onPageChanged: (i) {
                      setState(() => _page = i);
                      widget.onPageChanged?.call(i);
                    },
                    itemBuilder: widget.imageBuilder,
                  ),
                  if (widget.count > 1)
                    Positioned(
                      right: u(24),
                      bottom: u(24),
                      child: Container(
                        key: const Key('gallery-counter'),
                        padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(8)),
                        decoration: BoxDecoration(color: const Color(0xB3555560), borderRadius: BorderRadius.circular(u(30))),
                        child: Text(
                          '${_page + 1}/${widget.count}',
                          style: zHomeText(size: u(27), weight: FontWeight.w600, color: Colors.white, height: 1.2),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
