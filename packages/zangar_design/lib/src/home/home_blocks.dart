import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'home_icons.dart';
import 'home_tokens.dart';

RoundedRectangleBorder _outline(BuildContext context) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(context.hpx(24)),
      side: BorderSide(color: ZHomeColors.of(context).cardBorder, width: 1.2),
    );

/// A master near the customer: photo with the heart, name, trade and the published rating.
class ZNearbyMasterCard extends StatelessWidget {
  const ZNearbyMasterCard({super.key, required this.name, required this.onOpen, this.specialty, this.rating, this.reviews, this.photo, this.favorite = false, this.onFavorite, this.favoriteLabel = 'Favourite'});
  final String name;
  final String? specialty;

  /// Already formatted ("4,9"); null when the master has no published review yet, and then nothing is shown.
  final String? rating;
  final String? reviews;
  final Widget? photo;
  final bool favorite;
  final VoidCallback? onFavorite;
  final String favoriteLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: _outline(context),
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1.7,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  photo ?? ColoredBox(color: c.tile, child: Icon(Icons.person_rounded, size: u(130), color: c.accent.withValues(alpha: 0.45))),
                  if (onFavorite != null) ZCardHeart(favorite: favorite, label: favoriteLabel, onTap: onFavorite!),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(u(26), u(18), u(16), u(20)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                        if (specialty != null) Text(specialty!, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.hint, height: 1.35)),
                        if (rating != null) ...[
                          SizedBox(height: u(10)),
                          Row(children: [
                            Icon(Icons.star_rounded, size: u(36), color: const Color(0xFFFFB800)),
                            SizedBox(width: u(6)),
                            Text(rating!, style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                            if (reviews != null) Flexible(child: Text(' $reviews', maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.hint))),
                          ]),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: u(8)),
                  const ZCardChevron(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A special offer: "Скидка N%" on lavender, what it is for, a "details" pill and the service photo with the percent badge.
class ZOfferBanner extends StatelessWidget {
  const ZOfferBanner({super.key, required this.headline, required this.subtitle, required this.cta, required this.badge, required this.onTap, this.image});
  final String headline;
  final String subtitle;
  final String cta;
  final String badge;
  final Widget? image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.accentSoft,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(u(34)),
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 62,
              child: Padding(
                padding: EdgeInsets.fromLTRB(u(48), u(20), u(10), u(22)),
                child: FittedBox(
                  // Long names or a large system font shrink the block instead of overflowing it.
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: u(470),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(headline, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(46), weight: FontWeight.w800, color: c.accent, height: 1.15)),
                        Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.ink, height: 1.25)),
                        SizedBox(height: u(16)),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: u(34), vertical: u(10)),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(34))),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(cta, style: zHomeText(size: u(24), weight: FontWeight.w800, color: const Color(0xFF2D1DCC))),
                            SizedBox(width: u(22)),
                            Icon(Icons.arrow_forward_rounded, size: u(30), color: const Color(0xFF2D1DCC)),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 38,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image ?? Icon(Icons.local_offer_rounded, size: u(110), color: c.accent.withValues(alpha: 0.4)),
                  Positioned(
                    top: u(24),
                    right: u(24),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(8)),
                      decoration: BoxDecoration(color: const Color(0xFF4A22E0), borderRadius: BorderRadius.circular(u(28))),
                      child: Text(badge, style: zHomeText(size: u(26), weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Order again": the category icon, the service, the date of the finished order and the button.
class ZRepeatCard extends StatelessWidget {
  const ZRepeatCard({super.key, required this.title, required this.subtitle, required this.action, required this.onAction, this.iconKey});
  final String title;
  final String subtitle;
  final String action;
  final String? iconKey;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.card,
      shape: _outline(context),
      child: Padding(
        padding: EdgeInsets.all(u(20)),
        child: Row(
          children: [
            Container(
              width: u(100),
              height: u(80),
              decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(18))),
              child: Center(child: ZCategoryIcon(iconKey: iconKey, size: u(56))),
            ),
            SizedBox(width: u(26)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                  Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(24), color: c.hint, height: 1.35)),
                ],
              ),
            ),
            SizedBox(width: u(12)),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: u(270)),
              child: OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.accent,
                  side: BorderSide(color: c.accent, width: 1.2),
                  shape: const StadiumBorder(),
                  padding: EdgeInsets.symmetric(horizontal: u(24)),
                  minimumSize: const Size(48, 40),
                ),
                child: Text(action, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(24), weight: FontWeight.w800, color: c.accent, height: 1.15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cards in rows of [columns], each row as tall as its tallest card.
class ZCardGrid extends StatelessWidget {
  const ZCardGrid({super.key, required this.children, this.columns = 2, this.gap = 26});
  final List<Widget> children;
  final int columns;

  /// Gap between cards, in reference pixels.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i += columns) ...[
          if (i > 0) SizedBox(height: u(gap)),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) SizedBox(width: u(gap)),
                  Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
