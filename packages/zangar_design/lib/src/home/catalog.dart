import 'package:material_ui/material_ui.dart';

import 'home_icons.dart';
import 'home_tokens.dart';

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
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: zHomeText(size: u(36.5), weight: FontWeight.w800, color: c.ink, height: 1.2),
            ),
          ),
        ),
        if (action != null)
          InkWell(
            key: actionKey,
            onTap: onAction,
            borderRadius: BorderRadius.circular(u(12)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: u(6), vertical: u(10)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      action!,
                      style: zHomeText(size: u(34), weight: FontWeight.w600, color: c.accent),
                    ),
                    SizedBox(width: u(4)),
                    Icon(Icons.chevron_right_rounded, size: u(40), color: c.accent),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ZCategoryIcon(iconKey: iconKey, size: u(72)),
                SizedBox(height: u(6)),
                Text(
                  main,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: zHomeText(size: u(22), weight: FontWeight.w800, color: c.ink, height: 1.12),
                ),
                if (note != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      note,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: zHomeText(size: u(18), weight: FontWeight.w600, color: c.ink, height: 1.2),
                    ),
                  ),
              ],
            ),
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(u(36)),
        side: BorderSide(color: c.cardBorder, width: 1.2),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 405 / 187,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image ??
                      DecoratedBox(
                        decoration: BoxDecoration(color: c.tile),
                        child: Center(
                          child: Icon(Icons.home_repair_service_outlined, size: u(70), color: c.accent.withValues(alpha: 0.5)),
                        ),
                      ),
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
                              child: Icon(
                                favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                size: u(34),
                                color: favorite ? ZHomeColors.favorite : const Color(0xFF14123F),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(u(26), u(20), u(16), u(20)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(size: u(26), weight: FontWeight.w800, color: c.ink, height: 1.2),
                        ),
                        SizedBox(height: u(8)),
                        Text(
                          price,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(size: u(28), color: c.price, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: u(8)),
                  Container(
                    width: u(46),
                    height: u(46),
                    decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                    child: Icon(Icons.chevron_right_rounded, size: u(36), color: c.accent),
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
