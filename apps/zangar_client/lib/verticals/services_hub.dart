import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../home/home_controller.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return LayoutBuilder(
      builder: (context, box) => ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: Builder(builder: (context) {
          final u = context.hpx;
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: ColoredBox(
              color: c.page,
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
                      padding: EdgeInsets.fromLTRB(u(32), u(24), u(32), u(30)),
                      children: [
                        Text(s['tabCatalog'], style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink)),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            key: const Key('hub-city'),
                            style: TextButton.styleFrom(foregroundColor: c.hint, padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                            onPressed: () => openCityPicker(context),
                            icon: const Icon(Icons.location_on_outlined),
                            label: Text(city ?? s['hubChooseCity']),
                          ),
                        ),
                        SizedBox(height: u(16)),
                        ZHomeSearchBar(hint: s['homeSearchHint'], filtersLabel: s['homeFilters'], onTap: onSearch),
                        SizedBox(height: u(34)),
                        VerticalCards(controller: verticals, onOpen: onOpenVertical),
                        SizedBox(height: u(28)),
                        PayAfterWorkBanner(onChoose: () => onOpenVertical('home_services')),
                        if (categories.isNotEmpty) ...[
                          SizedBox(height: u(34)),
                          ZSectionHeader(title: s['homeCategories']),
                          SizedBox(height: u(6)),
                          Wrap(spacing: u(14), runSpacing: u(6), children: [
                            for (final k in categories)
                              ActionChip(
                                key: Key('hub-category-${k.id}'),
                                backgroundColor: c.tile,
                                side: BorderSide.none,
                                shape: const StadiumBorder(),
                                label: Text(k.title, style: zHomeText(size: u(24), weight: FontWeight.w600, color: c.ink)),
                                onPressed: () => onOpenCategory(k.id),
                              ),
                          ]),
                        ],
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
