import 'package:material_ui/material_ui.dart';

import '../home/home_cards.dart';
import '../home/home_controller.dart';
import '../home/v31_widgets.dart';
import '../ui/strings.dart';

/// The "Popular services" grid under the categories of «Дом и ремонт», from the same Home data (V2). Null while
/// there is nothing to show, so no empty block appears.
Widget? catalogPopular(BuildContext context, HomeController? home) {
  final cards = home?.data?.popular ?? const [];
  if (home == null || cards.isEmpty) return null;
  final s = Strings.of(context);
  return SliverPadding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    sliver: SliverToBoxAdapter(
      child: AccountTheme(
        builder: (context) => ListenableBuilder(
          listenable: home,
          builder: (context, _) => Column(
            key: const Key('catalog-popular'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              V31SectionHeader(title: s['homePopular']),
              for (final card in home.data?.popular ?? cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: HomeServiceCard(key: Key('catalog-popular-${card.id}'), card: card, onFavorite: () => toggleHomeFavorite(context, card.id)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
