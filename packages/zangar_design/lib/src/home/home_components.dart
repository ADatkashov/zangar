import 'package:material_ui/material_ui.dart';

import 'banner_art.dart';
import 'home_icons.dart';
import 'home_tokens.dart';
import 'zangar_logo.dart';

/// Header of the Home screen: logo, notifications bell with the unread dot, and the selected city.
class ZHomeHeader extends StatelessWidget {
  const ZHomeHeader({super.key, required this.cityName, required this.unread, required this.onBell, this.onCity, this.bellLabel = 'Notifications'});
  final String cityName;
  final int unread;
  final VoidCallback onBell;

  /// The city selector screen is a later task: until it exists the row is shown but not tappable.
  final VoidCallback? onCity;
  final String bellLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(padding: EdgeInsets.symmetric(horizontal: u(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        ZangarLogo(height: u(48)),
        const Spacer(),
        Semantics(
          button: true,
          label: bellLabel,
          child: InkResponse(
            key: const Key('open-notifications'),
            onTap: onBell,
            radius: u(40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: SizedBox(
              width: u(56),
              height: u(56),
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                Icon(Icons.notifications_none_rounded, size: u(46), color: c.ink),
                if (unread > 0)
                  Positioned(
                    key: const Key('unread-dot'),
                    top: u(2),
                    right: u(3),
                    child: Container(width: u(19), height: u(19), decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle, border: Border.all(color: c.page, width: u(2)))),
                  ),
              ]),
            ),
            ),
          ),
        ),
      ]),
      SizedBox(height: u(20)),
      InkWell(
        key: const Key('home-city'),
        onTap: onCity,
        borderRadius: BorderRadius.circular(u(12)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.location_on_outlined, size: u(38), color: c.ink),
            SizedBox(width: u(14)),
            Flexible(child: Text(cityName, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(33), weight: FontWeight.w800, color: c.ink, height: 1.1))),
            SizedBox(width: u(8)),
            Icon(Icons.keyboard_arrow_down_rounded, size: u(34), color: c.ink),
          ]),
          ),
        ),
      ),
    ]));
  }
}

/// Search bar of the Home screen. Tapping the field opens the existing catalog search; the filter icon is shown as in the design and
/// only reacts when [onFilters] is given (the filters screen is a later task).
class ZHomeSearchBar extends StatelessWidget {
  const ZHomeSearchBar({super.key, required this.hint, required this.onTap, this.onFilters, this.filtersLabel = 'Filters'});
  final String hint;
  final VoidCallback onTap;
  final VoidCallback? onFilters;
  final String filtersLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.field,
      borderRadius: BorderRadius.circular(u(40)),
      child: InkWell(
        key: const Key('home-search'),
        borderRadius: BorderRadius.circular(u(40)),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: u(80) < 48 ? 48 : u(80)),
          padding: EdgeInsets.symmetric(horizontal: u(40)),
          child: Row(children: [
            Icon(Icons.search_rounded, size: u(42), color: c.ink),
            SizedBox(width: u(24)),
            Expanded(child: Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28.5), color: c.ink, height: 1.2))),
            Semantics(button: onFilters != null, label: filtersLabel, child: GestureDetector(onTap: onFilters, behavior: HitTestBehavior.opaque, child: Icon(Icons.tune_rounded, size: u(44), color: c.ink))),
          ]),
        ),
      ),
    );
  }
}

/// One banner of the Home carousel. Pass [image] to show the server image over the art; without it the drawn artwork is used.
class ZPromoBanner extends StatelessWidget {
  const ZPromoBanner({super.key, required this.title, required this.subtitle, required this.cta, required this.onCta, this.image});
  final String title;
  final String subtitle;
  final String cta;
  final VoidCallback onCta;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AspectRatio(
      aspectRatio: 823 / 342,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(40)),
        child: Stack(fit: StackFit.expand, children: [
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: c.bannerGradient, stops: const [0, 0.45, 1]))),
          Positioned.fill(child: ZBannerArt(dark: dark)),
          if (image != null) Positioned.fill(child: image!),
          Padding(
            padding: EdgeInsets.fromLTRB(u(44), u(30), u(30), u(30)),
            child: LayoutBuilder(builder: (context, box) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(
                  child: FittedBox(
                    // Never overflows: when the texts are long or the system font is large the block scales down instead.
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: box.maxWidth * 0.55,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(41), weight: FontWeight.w800, color: Colors.white, height: 1.18)),
                        SizedBox(height: u(8)),
                        SizedBox(width: box.maxWidth * 0.55, child: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(25), color: const Color(0xFFEDE9FF), height: 1.3))),
                      ]),
                    ),
                  ),
                ),
                SizedBox(height: u(8)),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(u(34)),
                  child: InkWell(
                    key: const Key('banner-cta'),
                    borderRadius: BorderRadius.circular(u(34)),
                    onTap: onCta,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(17)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: Text(cta, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w700, color: const Color(0xFF14123F)))),
                        SizedBox(width: u(24)),
                        Icon(Icons.arrow_forward_rounded, size: u(34), color: const Color(0xFF14123F)),
                      ]),
                    ),
                  ),
                ),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

/// Carousel position dots (the active one is larger and saturated).
class ZCarouselDots extends StatelessWidget {
  const ZCarouselDots({super.key, required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: EdgeInsets.symmetric(horizontal: u(7.5)),
          width: i == index ? u(17) : u(14),
          height: i == index ? u(17) : u(14),
          decoration: BoxDecoration(shape: BoxShape.circle, color: i == index ? c.dotActive : c.dotIdle),
        ),
    ]);
  }
}

/// Section title with an optional trailing link ("Все >").
class ZSectionHeader extends StatelessWidget {
  const ZSectionHeader({super.key, required this.title, this.action, this.onAction, this.actionKey});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Row(children: [
      Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(36.5), weight: FontWeight.w800, color: c.ink, height: 1.2)))),
      if (action != null)
        InkWell(
          key: actionKey,
          onTap: onAction,
          borderRadius: BorderRadius.circular(u(12)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
            padding: EdgeInsets.symmetric(horizontal: u(6), vertical: u(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(action!, style: zHomeText(size: u(34), weight: FontWeight.w600, color: c.accent)),
              SizedBox(width: u(4)),
              Icon(Icons.chevron_right_rounded, size: u(40), color: c.accent),
            ]),
          ),
          ),
        ),
    ]);
  }
}

/// Category tile: contour icon above the title. A trailing "(…)" of the title is shown as a smaller second line (as in the design).
class ZCategoryTile extends StatelessWidget {
  const ZCategoryTile({super.key, required this.iconKey, required this.title, required this.onTap});
  final String? iconKey;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final open = title.indexOf(' (');
    final main = open > 0 ? title.substring(0, open) : title;
    final note = open > 0 ? title.substring(open + 1) : null;
    return Material(
      color: c.tile,
      borderRadius: BorderRadius.circular(u(30)),
      child: InkWell(
        borderRadius: BorderRadius.circular(u(30)),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: u(161)),
          child: Padding(
          padding: EdgeInsets.fromLTRB(u(16), u(19), u(16), u(18)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ZCategoryIcon(iconKey: iconKey, size: u(72)),
            SizedBox(height: u(6)),
            Text(main, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(22), weight: FontWeight.w800, color: c.ink, height: 1.12)),
            if (note != null) FittedBox(fit: BoxFit.scaleDown, child: Text(note, textAlign: TextAlign.center, maxLines: 1, style: zHomeText(size: u(18), weight: FontWeight.w600, color: c.ink, height: 1.2))),
          ]),
        ),
        ),
      ),
    );
  }
}

/// Popular service card: photo with the favourite heart, title, "from" price and the open button.
class ZPopularCard extends StatelessWidget {
  const ZPopularCard({
    super.key,
    required this.title,
    required this.price,
    required this.favorite,
    required this.onFavorite,
    required this.onOpen,
    this.image,
    this.favoriteLabel = 'Favourite',
  });
  final String title;
  final String price;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback onOpen;

  /// The server photo; without one a neutral placeholder is drawn (no stock picture is invented).
  final Widget? image;
  final String favoriteLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(u(36)), side: BorderSide(color: c.cardBorder, width: 1.2)),
      child: InkWell(
        onTap: onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(
            aspectRatio: 405 / 187,
            child: Stack(fit: StackFit.expand, children: [
              image ?? DecoratedBox(decoration: BoxDecoration(color: c.tile), child: Center(child: Icon(Icons.home_repair_service_outlined, size: u(70), color: c.accent.withValues(alpha: 0.5)))),
              Positioned(
                top: (u(16) - (u(54) < 48 ? (48 - u(54)) / 2 : 0)).clamp(0, double.infinity),
                right: (u(16) - (u(54) < 48 ? (48 - u(54)) / 2 : 0)).clamp(0, double.infinity),
                child: Semantics(
                  button: true,
                  toggled: favorite,
                  label: favoriteLabel,
                  child: GestureDetector(
                    key: const Key('favorite-toggle'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onFavorite,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      child: Center(
                        child: Container(
                          width: u(54),
                          height: u(54),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: u(34), color: favorite ? const Color(0xFFE11D48) : const Color(0xFF14123F)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(u(26), u(20), u(16), u(20)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                  SizedBox(height: u(8)),
                  Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.price, height: 1.2)),
                ]),
              ),
              SizedBox(width: u(8)),
              Container(
                width: u(46),
                height: u(46),
                decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                child: Icon(Icons.chevron_right_rounded, size: u(36), color: c.accent),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Bottom navigation in the Home design: filled indigo icon and bold label for the active tab, outlined dark icons for the others.
class ZHomeNavBar extends StatelessWidget {
  const ZHomeNavBar({super.key, required this.items, required this.index, required this.onSelected, this.wrapLabels = false});
  final bool wrapLabels;
  final List<ZHomeNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.navBar,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.cardBorder, width: 1))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(top: u(12), bottom: u(4)),
            child: Row(children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: items[i].label,
                    onTap: () => onSelected(i),
                    excludeSemantics: true,
                    child: InkResponse(
                      key: items[i].key,
                      onTap: () => onSelected(i),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: u(96) < 48 ? 48 : u(96)),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(i == index ? items[i].activeIcon : items[i].icon, size: u(58), color: i == index ? c.accent : c.navIdle),
                          SizedBox(height: u(2)),
                          Text(items[i].label, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4), textAlign: TextAlign.center, maxLines: wrapLabels ? null : 1, overflow: wrapLabels ? TextOverflow.visible : TextOverflow.ellipsis, style: zHomeText(size: u(22.5), weight: i == index ? FontWeight.w800 : FontWeight.w600, color: i == index ? c.accent : c.navIdle, height: 1.2)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class ZHomeNavItem {
  const ZHomeNavItem({required this.key, required this.icon, required this.activeIcon, required this.label});
  final Key key;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}
