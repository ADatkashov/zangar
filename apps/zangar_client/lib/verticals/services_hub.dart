import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/scope.dart' show CheckoutScope;
import '../home/home_cards.dart' show homePhoto;
import '../home/home_categories.dart' show CategoryPhotos;
import '../home/home_controller.dart';
import '../home/v31_widgets.dart';
import '../search/search_api.dart';
import '../search/search_controller.dart' show SearchTab;
import '../search/search_screen.dart';
import '../shell/city_picker_screen.dart';
import '../ui/strings.dart';
import 'pay_banner.dart';
import 'vertical_cards.dart';
import 'verticals_controller.dart';

/// The "Services" tab of the super app: the directions available in the city and the popular categories.
class ServicesHub extends StatelessWidget {
  const ServicesHub({super.key, required this.home, required this.verticals, required this.onSearch, required this.onOpenVertical, required this.onOpenCategory});

  final HomeController home;
  final VerticalsController verticals;
  final VoidCallback onSearch;
  final ValueChanged<String> onOpenVertical;
  final ValueChanged<String> onOpenCategory;

  void _openMasters(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    final search = api is SearchApi ? api as SearchApi : const NotConnectedSearchApi();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchScreen(api: search, city: home.citySlug, initialTab: SearchTab.masters)));
  }

  @override
  Widget build(BuildContext context) => AccountTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return LayoutBuilder(
      builder: (context, box) => ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: Builder(builder: (context) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: ColoredBox(
              color: z.bg,
              child: ListenableBuilder(
                listenable: home,
                builder: (context, _) {
                  final categories = home.data?.categories ?? const [];
                  final city = home.cityName;
                  return RefreshIndicator(
                    onRefresh: () async {
                      await home.refresh();
                      await verticals.load(city: home.citySlug, lang: s.lang, force: true);
                    },
                    child: ListView(
                      key: const Key('services-hub'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        Semantics(header: true, child: Text(s['tabCatalog'], style: ZV31Text.headline.copyWith(color: z.ink))),
                        if (city != null)
                          const SizedBox(height: 12)
                        else
                          Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            key: const Key('hub-city'),
                            style: TextButton.styleFrom(foregroundColor: z.inkMuted, padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                            onPressed: () => openCityPicker(context),
                            icon: ZV31Icon(ZV31Glyph.mapPin, size: 18, color: z.primary),
                            label: Text(s['hubChooseCity'], style: ZV31Text.label.copyWith(color: z.ink)),
                          ),
                        ),
                        Material(
                          color: z.surfaceAlt,
                          borderRadius: BorderRadius.circular(z.radiusControl),
                          child: InkWell(
                            key: const Key('home-search'),
                            borderRadius: BorderRadius.circular(z.radiusControl),
                            onTap: onSearch,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                child: Row(children: [
                                  ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink),
                                  const SizedBox(width: 14),
                                  Expanded(child: Text(s['homeSearchHint'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.body.copyWith(color: z.inkMuted))),
                                ]),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        VerticalCards(controller: verticals, onOpen: onOpenVertical),
                        if (categories.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          V31SectionHeader(title: s['homeCategories']),
                          const SizedBox(height: 4),
                          CategoryPhotos(
                            city: home.citySlug,
                            refresh: home.data!,
                            builder: (context, urlOf) => LayoutBuilder(builder: (context, box) {
                            final width = (box.maxWidth - 2 * 12) / 3;
                            return Wrap(spacing: 12, runSpacing: 12, children: [
                              for (final k in categories)
                                SizedBox(
                                  width: width,
                                  child: V31Card(
                                    inkKey: Key('hub-category-${k.id}'),
                                    onTap: () => onOpenCategory(k.id),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                      SizedBox(
                                        height: 64,
                                        child: homePhoto(urlOf(k.id), logicalWidth: width) ??
                                            ColoredBox(color: z.surfaceAlt, child: Center(child: ZCategoryIcon(iconKey: k.icon, size: 30, color: z.primary))),
                                      ),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(minHeight: 48),
                                        child: Padding(padding: const EdgeInsets.fromLTRB(6, 10, 6, 10), child: _TileTitle(k.title, ZV31Text.subtitle.copyWith(color: z.ink, fontSize: 15))),
                                      ),
                                    ]),
                                  ),
                                ),
                            ]);
                          }),
                          ),
                        ],
                        const SizedBox(height: 8),
                        ZV31ListRow(key: const Key('hub-masters'), icon: ZV31Glyph.user, title: s['hubMasters'], onTap: () => _openMasters(context)),
                        const SizedBox(height: 8),
                        PayAfterWorkBanner(onChoose: () => onOpenVertical('home_services')),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// A tile title that wraps between words only: the text shrinks until its longest word fits the tile.
class _TileTitle extends StatelessWidget {
  const _TileTitle(this.title, this.style);
  final String title;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var widest = 0.0;
        for (final word in title.split(RegExp(r'\s+'))) {
          final painter = TextPainter(text: TextSpan(text: word, style: DefaultTextStyle.of(context).style.merge(style)), textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))..layout();
          if (painter.width > widest) widest = painter.width;
          painter.dispose();
        }
        final fit = widest > box.maxWidth ? (box.maxWidth / widest) * 0.98 : 1.0;
        return Text(title, style: style.copyWith(fontSize: style.fontSize! * fit));
      });
}
