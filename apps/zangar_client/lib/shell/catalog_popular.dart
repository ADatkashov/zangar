import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../home/home_cards.dart';
import '../home/home_controller.dart';
import '../ui/strings.dart';

/// The "Popular services" grid under the categories of «Дом и ремонт», from the same Home data (V2). Null while
/// there is nothing to show, so no empty block appears.
Widget? catalogPopular(BuildContext context, HomeController? home) {
  final cards = home?.data?.popular ?? const [];
  if (home == null || cards.isEmpty) return null;
  final s = Strings.of(context);
  return SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    sliver: SliverToBoxAdapter(child: LayoutBuilder(
      builder: (context, box) => ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: ListenableBuilder(
          listenable: home,
          builder: (context, _) => Column(
            key: const Key('catalog-popular'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(s['homePopular'], style: zHomeText(size: context.hpx(34), weight: FontWeight.w800, color: ZHomeColors.of(context).ink))),
              SizedBox(height: context.hpx(20)),
              ZCardGrid(children: [
                for (final card in home.data?.popular ?? cards)
                  HomeServiceCard(key: Key('catalog-popular-${card.id}'), card: card, onFavorite: () => toggleHomeFavorite(context, card.id)),
              ]),
            ],
          ),
        ),
      ),
    )),
  );
}
