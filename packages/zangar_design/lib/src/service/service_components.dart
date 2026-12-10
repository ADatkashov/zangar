import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Components of the Client "service details" screen. They hold no business data: every text, price and image is passed in by the app
/// (which gets it from the server). Sizes are reference pixels of the approved mock-up (see [ZHomeScale]); colours come from [ZHomeColors],
/// so the light theme follows the reference and the dark theme keeps the same structure.

const _star = Color(0xFFFFB400);
const _check = Color(0xFF1FA463);
const _heartOn = Color(0xFFE11D48);

/// True when the user's font scale is large enough that side-by-side rows must stack to keep every word visible.
bool zLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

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
            child: SizedBox(width: u(84), height: u(84), child: Icon(icon, size: u(46), color: color)),
          ),
        );
    return Container(
      color: c.page,
      padding: EdgeInsets.fromLTRB(u(20), u(14), u(20), u(14)),
      child: Row(children: [
        action(const Key('details-back'), Icons.arrow_back_rounded, c.ink, backLabel, onBack),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: u(10)),
            child: Text(title, textAlign: TextAlign.start, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink, height: 1.2)),
          ),
        ),
        action(const Key('details-favorite'), favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, favorite ? _heartOn : c.ink, favoriteLabel, onFavorite, toggled: favorite),
        action(const Key('details-share'), Icons.ios_share_rounded, c.ink, shareLabel, onShare),
      ]),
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
                decoration: BoxDecoration(color: c.tile, border: Border.all(color: c.cardBorder), borderRadius: radius),
                child: Center(child: Icon(Icons.image_outlined, size: u(96), color: c.accent.withValues(alpha: 0.5), semanticLabel: widget.placeholderLabel)),
              )
            : Stack(fit: StackFit.expand, children: [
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
                      child: Text('${_page + 1}/${widget.count}', style: zHomeText(size: u(27), weight: FontWeight.w600, color: Colors.white, height: 1.2)),
                    ),
                  ),
              ]),
      ),
    );
  }
}

/// Yellow star + rating + review count line. [rating] null renders only the [reviews] text (the "no reviews yet" state).
class ZServiceRating extends StatelessWidget {
  const ZServiceRating({super.key, this.rating, required this.reviews, this.size = 30, this.parenthesize = false});
  final String? rating;
  final String reviews;
  final double size;

  /// Shows the count in brackets, "(328 отзывов)", as the reference does; false for text such as "no reviews yet".
  final bool parenthesize;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: u(8), runSpacing: u(4), children: [
      if (rating != null) ...[
        Icon(Icons.star_rounded, size: u(size + 12), color: _star),
        Text(rating!, style: zHomeText(size: u(size), weight: FontWeight.w800, color: c.ink, height: 1.2)),
      ],
      Text(parenthesize ? '($reviews)' : reviews, style: zHomeText(size: u(size - 2), color: parenthesize ? c.ink.withValues(alpha: 0.85) : c.hint, height: 1.2)),
    ]);
  }
}

/// Main card: title, description, rating and the price.
class ZServiceInfoCard extends StatelessWidget {
  const ZServiceInfoCard({super.key, required this.title, required this.description, required this.rating, required this.price, this.footer});
  final String title;
  final String description;
  final Widget rating;

  /// The advantage tiles shown inside the card under the rating line (null or empty: none).
  final Widget? footer;

  /// The already formatted price ("от 6 000 ₸"); null hides it (nothing is invented).
  final String? price;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final priceText = price == null
        ? null
        : Text(price!, key: const Key('details-price'), style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.price, height: 1.15));
    final titleBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, key: const Key('details-title'), style: zHomeText(size: u(44), weight: FontWeight.w800, color: c.ink, height: 1.15)),
      if (description.isNotEmpty) ...[
        SizedBox(height: u(10)),
        Text(description, style: zHomeText(size: u(28), color: c.ink.withValues(alpha: 0.85), height: 1.3)),
      ],
      SizedBox(height: u(18)),
    ]);
    // As in the reference the title and the description use the whole card width; the rating and the price share the last line.
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      titleBlock,
      if (zLargeText(context) || priceText == null) ...[rating, if (priceText != null) ...[SizedBox(height: u(16)), priceText]]
      else
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: rating),
          SizedBox(width: u(20)),
          Flexible(child: Align(alignment: Alignment.centerRight, child: priceText)),
        ]),
    ]);
    return _CardShell(
      padding: EdgeInsets.all(u(32)),
      child: footer == null ? head : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, SizedBox(height: u(26)), footer!]),
    );
  }
}

/// One advantage tile (icon above text).
@immutable
class ZBenefit {
  const ZBenefit(this.icon, this.text);
  final IconData icon;
  final String text;
}

/// Row of equal advantage tiles; stacks vertically for very large system fonts so no word is cut.
class ZBenefitsRow extends StatelessWidget {
  const ZBenefitsRow({super.key, required this.items});
  final List<ZBenefit> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    Widget tile(ZBenefit b, bool wide) => Container(
          constraints: BoxConstraints(minHeight: u(96)),
          padding: EdgeInsets.symmetric(horizontal: u(wide ? 24 : 16), vertical: u(14)),
          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(30))),
          child: Row(children: [
            Icon(b.icon, size: u(wide ? 52 : 50), color: c.accent),
            SizedBox(width: u(wide ? 20 : 12)),
            Expanded(child: Text(b.text, style: zHomeText(size: u(wide ? 26 : 23), weight: FontWeight.w500, color: c.ink, height: 1.2))),
          ]),
        );
    if (zLargeText(context)) {
      return Column(children: [for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(height: u(16)), SizedBox(width: double.infinity, child: tile(items[i], true))]]);
    }
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(width: u(14)), Expanded(child: tile(items[i], false))],
      ]),
    );
  }
}

/// "What is included": bold title and a soft block with green check marks.
class ZIncludedCard extends StatelessWidget {
  const ZIncludedCard({super.key, required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return _CardShell(
      padding: EdgeInsets.all(u(32)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.2)),
        SizedBox(height: u(18)),
        Container(
          key: const Key('included-list'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: u(20), vertical: u(22)),
          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
          child: Column(children: [
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : u(14)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: u(38),
                    height: u(38),
                    decoration: BoxDecoration(color: _check.withValues(alpha: 0.14), shape: BoxShape.circle),
                    child: Icon(Icons.check_rounded, size: u(32), color: _check),
                  ),
                  SizedBox(width: u(22)),
                  Expanded(child: Padding(padding: EdgeInsets.only(top: u(4)), child: Text(items[i], style: zHomeText(size: u(28), color: c.ink, height: 1.2)))),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Recommended master: photo, name with the verified badge, specialty, experience and rating. Tapping opens the profile.
class ZMasterCard extends StatelessWidget {
  const ZMasterCard({
    super.key,
    required this.name,
    required this.photo,
    required this.rating,
    required this.verified,
    this.specialty,
    this.experience,
    this.verifiedLabel = 'Verified',
    this.onTap,
  });
  final String name;

  /// The server photo; without one the initial is drawn (no stock face is invented).
  final Widget? photo;
  final String? specialty;
  final String? experience;
  final Widget rating;
  final bool verified;
  final String verifiedLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final photoW = u(197), photoH = u(165);
    return Material(
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(u(36)), side: BorderSide(color: c.cardBorder, width: 1.2)),
      child: InkWell(
        key: const Key('master-card'),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(32), vertical: u(24)),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(u(20)),
              child: SizedBox(
                width: photoW,
                height: photoH,
                child: photo ??
                    ColoredBox(
                      color: c.accentSoft,
                      child: Center(child: Text(name.isEmpty ? '' : String.fromCharCode(name.runes.first).toUpperCase(), style: zHomeText(size: u(56), weight: FontWeight.w800, color: c.accent))),
                    ),
              ),
            ),
            SizedBox(width: u(26)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: u(10), children: [
                  Text(name, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                  if (verified)
                    Semantics(
                      label: verifiedLabel,
                      child: Icon(Icons.verified_rounded, key: const Key('master-verified'), size: u(40), color: c.accent),
                    ),
                ]),
                if (specialty != null || experience != null)
                  Padding(
                    padding: EdgeInsets.only(top: u(6)),
                    child: Text([?specialty, ?experience].join(' • '), style: zHomeText(size: u(26), color: c.accent, height: 1.25)),
                  ),
                Padding(padding: EdgeInsets.only(top: u(10)), child: rating),
              ]),
            ),
            SizedBox(width: u(8)),
            if (onTap != null) Icon(Icons.chevron_right_rounded, size: u(52), color: c.ink),
          ]),
        ),
      ),
    );
  }
}

/// Pinned bottom bar with the purple gradient order button. [onPressed] null shows the disabled state.
class ZServiceOrderBar extends StatelessWidget {
  const ZServiceOrderBar({super.key, required this.label, required this.onPressed, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    final colors = enabled ? const [Color(0xFF4100DF), Color(0xFF692BFF)] : [c.dotIdle, c.dotIdle]; // the brand violet of the selected catalog chip
    return Container(
      decoration: BoxDecoration(color: c.page, border: Border(top: BorderSide(color: c.cardBorder, width: 1))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(26), u(28), u(26), u(22)),
          child: Semantics(
            button: true,
            enabled: enabled,
            label: label,
            child: Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(gradient: LinearGradient(colors: [colors.first, colors.last]), borderRadius: BorderRadius.circular(u(48))),
                child: InkWell(
                  key: const Key('order-button'),
                  borderRadius: BorderRadius.circular(u(48)),
                  onTap: enabled ? onPressed : null,
                  child: Container(
                    constraints: BoxConstraints(minHeight: u(96)),
                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(14)),
                    alignment: Alignment.center,
                    child: busy
                        ? SizedBox(width: u(44), height: u(44), child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                        : Text(label, textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: enabled ? Colors.white : c.hint, height: 1.2)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder, width: 1.2)),
      child: child,
    );
  }
}
