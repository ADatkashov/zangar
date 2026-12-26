import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../home/home_api.dart';
import '../../home/home_models.dart';
import '../../home/home_offers.dart';
import '../../marketing/banners_api.dart';
import '../../shell/unsaved_guard.dart';
import '../admins/admin_parts.dart' show TopTab;
import '../localization/loc.dart';
import '../marketing_screen.dart';
import '../section_layout.dart';
import 'blocks_tab.dart';
import 'collection_form.dart';
import 'home_cards.dart';
import 'home_list_tab.dart';
import 'home_parts.dart';
import 'offer_form.dart';

enum HomeTab { blocks, banners, collections, offers }

/// «Home screen management»: what the Client Home shows, in which order, where and when.
class HomeManagementScreen extends StatefulWidget {
  const HomeManagementScreen({
    super.key,
    required this.api,
    required this.catalog,
    this.banners,
    this.guard,
    this.onGoHome,
    this.onGoSettings,
  });
  final HomeManagementApi api;
  final CatalogApi catalog;

  /// The banners tab is offered only with the banner client.
  final BannersApi? banners;
  final SectionDraftGuard? guard;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<HomeManagementScreen> createState() => _HomeManagementScreenState();
}

class _HomeManagementScreenState extends State<HomeManagementScreen> {
  late final _guard = widget.guard ?? SectionDraftGuard();
  final _blocks = GlobalKey<BlocksTabState>();
  final _collections = GlobalKey<HomeListTabState<HomeCollection>>();
  final _offers = GlobalKey<HomeListTabState<HomeOffer>>();
  late final _tabs = [
    for (final t in HomeTab.values)
      if (t != HomeTab.banners || widget.banners != null) t,
  ];
  HomeTab _tab = HomeTab.blocks;
  final _visited = {HomeTab.blocks};
  int _bannersGeneration = 0;

  Future<void> _refresh() async {
    switch (_tab) {
      case HomeTab.blocks:
        if (_guard.dirty && await confirmDiscard(context) != true) return;
        await _blocks.currentState?.reload();
      case HomeTab.banners:
        setState(() => _bannersGeneration++);
      case HomeTab.collections:
        await _collections.currentState?.reload();
      case HomeTab.offers:
        await _offers.currentState?.reload();
    }
  }

  Widget _body(Loc l, HomeTab tab) => switch (tab) {
    HomeTab.blocks => BlocksTab(
      key: _blocks,
      api: widget.api,
      catalog: widget.catalog,
      guard: _guard,
      onHome: widget.onGoHome,
      onSettings: widget.onGoSettings,
    ),
    HomeTab.banners => MarketingScreen(
      key: ValueKey('home-banners-$_bannersGeneration'),
      api: widget.banners!,
      bannersOnly: true,
      onGoHome: widget.onGoHome,
      onGoSettings: widget.onGoSettings,
    ),
    HomeTab.collections => HomeListTab<HomeCollection>(
      key: _collections,
      catalog: widget.catalog,
      load: widget.api.collections,
      createLabel: l['hmCreateCollection'],
      emptyLabel: l['hmNoCollections'],
      itemBuilder: collectionCard,
      formBuilder: (item, directory, probe) =>
          CollectionForm(api: widget.api, directory: directory, probe: probe, collection: item),
      onHome: widget.onGoHome,
      onSettings: widget.onGoSettings,
    ),
    HomeTab.offers => HomeListTab<HomeOffer>(
      key: _offers,
      catalog: widget.catalog,
      load: widget.api.offers,
      createLabel: l['hmCreateOffer'],
      emptyLabel: l['hmNoOffers'],
      header: HomeNotice(l['hmRealDiscount'], icon: Icons.warning_amber_outlined, warning: true),
      itemBuilder: offerCard,
      formBuilder: (item, directory, probe) => OfferForm(api: widget.api, directory: directory, probe: probe, offer: item),
      onHome: widget.onGoHome,
      onSettings: widget.onGoSettings,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    String label(HomeTab t) => l['hmTab${t.name[0].toUpperCase()}${t.name.substring(1)}'];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: l['tabHomeScreen'],
            subtitle: l['hmSubtitle'],
            actions: [
              IconButton(key: const Key('home-refresh'), tooltip: l['refresh'], onPressed: _refresh, icon: const Icon(Icons.refresh)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          ScrollableTabs(
            children: [
              for (final t in _tabs)
                KeyedSubtree(
                  key: Key('home-tab-${t.name}'),
                  child: TopTab(
                    label: label(t),
                    selected: _tab == t,
                    onTap: () => setState(() {
                      _tab = t;
                      _visited.add(t);
                    }),
                  ),
                ),
            ],
          ),
          // Visited tabs stay alive, so a draft survives a look at another tab.
          Expanded(
            child: IndexedStack(
              index: _tabs.indexOf(_tab),
              children: [
                for (final t in _tabs) _visited.contains(t) ? _body(l, t) : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
