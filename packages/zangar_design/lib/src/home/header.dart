import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';
import 'zangar_logo.dart';

/// Header of the Home screen: logo, notifications bell with the unread dot, and the selected city.
class ZHomeHeader extends StatelessWidget {
  const ZHomeHeader({super.key, required this.cityName, required this.unread, required this.onBell, this.onCity, this.bellLabel = 'Notifications', this.onTheme, this.themeLabel = 'Theme', this.note});
  final String cityName;
  final int unread;
  final VoidCallback onBell;

  /// The city selector screen is a later task: until it exists the row is shown but not tappable.
  final VoidCallback? onCity;
  final String bellLabel;

  /// Light/dark switch next to the bell; hidden when null.
  final VoidCallback? onTheme;
  final String themeLabel;

  /// A short promise shown opposite the city (for example the zero commission).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ZangarLogo(height: u(52)),
              const Spacer(),
              if (onTheme != null)
                IconButton(
                  key: const Key('home-theme'),
                  tooltip: themeLabel,
                  onPressed: onTheme,
                  icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: u(46), color: c.ink),
                ),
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
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Icon(Icons.notifications_none_rounded, size: u(52), color: c.ink),
                          if (unread > 0)
                            Positioned(
                              key: const Key('unread-dot'),
                              top: u(2),
                              right: u(3),
                              child: Container(
                                width: u(19),
                                height: u(19),
                                decoration: BoxDecoration(
                                  color: c.badge,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.page, width: u(2)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: u(8)),
          Row(children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
            key: const Key('home-city'),
            onTap: onCity,
            borderRadius: BorderRadius.circular(u(12)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on_outlined, size: u(38), color: c.ink),
                    SizedBox(width: u(14)),
                    Flexible(
                      child: Text(
                        cityName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: zHomeText(size: u(33), weight: FontWeight.w800, color: c.ink, height: 1.1),
                      ),
                    ),
                    SizedBox(width: u(8)),
                    Icon(Icons.keyboard_arrow_down_rounded, size: u(34), color: c.ink),
                  ],
                ),
              ),
            ),
          ),
              ),
            ),
            if (note != null)
              Flexible(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(10)),
                  decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(u(18))),
                  child: Text(note!, style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.accent, height: 1.2)),
                ),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Search bar of the Home screen. Tapping the field opens the existing catalog search; the filter icon is shown as in the design and
/// opens the search filters.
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
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: u(42), color: c.ink),
              SizedBox(width: u(24)),
              Expanded(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: zHomeText(size: u(30), color: c.ink, height: 1.2),
                ),
              ),
              Semantics(
                button: onFilters != null,
                label: filtersLabel,
                child: GestureDetector(
                  onTap: onFilters,
                  behavior: HitTestBehavior.opaque,
                  child: ConstrainedBox(
                    key: const Key('home-filters'),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: Align(alignment: Alignment.centerRight, child: Icon(Icons.tune_rounded, size: u(44), color: c.ink)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
