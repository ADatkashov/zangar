import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// V3.1 Home header: the logo, the city and the bell with its unread dot. The theme is chosen in Settings.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.cityName, required this.unread, required this.onBell, required this.onCity});
  final String? cityName;
  final int unread;
  final VoidCallback onBell;
  final VoidCallback onCity;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final city = InkWell(
      key: const Key('home-city'),
      onTap: onCity,
      borderRadius: BorderRadius.circular(z.radiusChip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ZV31Icon(ZV31Glyph.mapPin, size: 18, color: z.primary),
          const SizedBox(width: 4),
          Flexible(child: Text(cityName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.label.copyWith(color: z.ink))),
          const SizedBox(width: 2),
          ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: z.inkMuted),
        ]),
      ),
    );
    return Row(children: [
      const ZangarLogo(height: 22),
      const SizedBox(width: 8),
      Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: city)),
      Semantics(
        button: true,
        label: s['notifications'],
        child: InkResponse(
          key: const Key('open-notifications'),
          onTap: onBell,
          radius: 24,
          child: SizedBox.square(
            dimension: 48,
            child: Stack(alignment: Alignment.center, children: [
              ZV31Icon(ZV31Glyph.bell, size: 24, color: z.ink),
              if (unread > 0)
                Positioned(
                  key: const Key('unread-dot'),
                  top: 10,
                  right: 10,
                  child: Container(width: 10, height: 10, decoration: BoxDecoration(color: z.accent, shape: BoxShape.circle, border: Border.all(color: z.bg, width: 2))),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// V3.1 search field of Home: tapping it opens the catalog search; the .
class HomeSearch extends StatelessWidget {
  const HomeSearch({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Material(
      color: z.surfaceAlt,
      borderRadius: BorderRadius.circular(z.radiusControl),
      child: InkWell(
        key: const Key('home-search'),
        borderRadius: BorderRadius.circular(z.radiusControl),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(children: [
              ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink),
              const SizedBox(width: 12),
              Expanded(child: Text(s['homeSearchExamples'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.body.copyWith(color: z.inkMuted))),
            ]),
          ),
        ),
      ),
    );
  }
}
