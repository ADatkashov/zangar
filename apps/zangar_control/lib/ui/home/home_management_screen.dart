import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../catalog/catalog_api.dart';
import '../../home/home_api.dart';
import '../../home/home_models.dart';
import '../../home/home_offers.dart';
import '../../marketing/banners_api.dart';
import '../../shell/unsaved_guard.dart';
import '../dispute_v31.dart' show v31Scope;
import '../localization/loc.dart';
import '../marketing_screen.dart';
import '../strings.dart';
import '../v31_tabs.dart';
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
    this.onGoMarketing,
  });
  final HomeManagementApi api;
  final CatalogApi catalog;

  /// The banners tab is offered only with the banner client.
  final BannersApi? banners;
  final SectionDraftGuard? guard;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  /// Opens the marketing section (the last chip of the frame).
  final VoidCallback? onGoMarketing;

  @override
  State<HomeManagementScreen> createState() => _HomeManagementScreenState();
}

class _HomeManagementScreenState extends State<HomeManagementScreen> {
  late final _guard = widget.guard ?? SectionDraftGuard();
  final _blocks = GlobalKey<BlocksTabState>();
  final _cityPick = ValueNotifier<CityPick?>(null);
  final _collections = GlobalKey<HomeListTabState<HomeCollection>>();
  final _offers = GlobalKey<HomeListTabState<HomeOffer>>();
  late final _tabs = [
    for (final t in HomeTab.values)
      if (t != HomeTab.banners || widget.banners != null) t,
  ];
  HomeTab _tab = HomeTab.blocks;
  final _visited = {HomeTab.blocks};
  final _bannersKey = GlobalKey<MarketingScreenState>();

  @override
  void dispose() {
    _cityPick.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    switch (_tab) {
      case HomeTab.blocks:
        if (_guard.dirty && await confirmDiscard(context) != true) return;
        await _blocks.currentState?.reload();
      case HomeTab.banners:
        break;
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
      cityPick: _cityPick,
    ),
    HomeTab.banners => MarketingScreen(
      key: _bannersKey,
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
  Widget build(BuildContext context) => v31Scope(_page);

  Widget _page(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    String label(HomeTab t) => l['hmTab${t.name[0].toUpperCase()}${t.name.substring(1)}'];
    final phone = MediaQuery.sizeOf(context).width < v31PhoneWidth;
    final tabs = V31TabChips(
      items: [
        for (final t in _tabs)
          (
            key: Key('home-tab-${t.name}'),
            label: label(t),
            selected: _tab == t,
            onTap: () => setState(() {
              _tab = t;
              _visited.add(t);
            }),
          ),
        if (widget.onGoMarketing != null && AccessScope.can(context, Perm.marketingRead))
          (key: const Key('home-tab-marketing'), label: l['tabMarketing'], selected: false, onTap: widget.onGoMarketing!),
      ],
    );
    final city = ValueListenableBuilder<CityPick?>(
      valueListenable: _cityPick,
      builder: (context, pick, _) =>
          pick == null || _tab != HomeTab.blocks ? const SizedBox.shrink() : CityPill(pick: pick),
    );
    final refresh = IconButton(
      key: const Key('home-refresh'),
      tooltip: l['refresh'],
      onPressed: _refresh,
      icon: const Icon(Icons.refresh),
    );
    // The banner frame (127:250624) draws «create» beside the chips and no refresh.
    final banners = _tab == HomeTab.banners;
    final create = !banners || !AccessScope.can(context, Perm.marketingWrite)
        ? null
        : phone
        ? IconButton.filled(key: const Key('mkt-create'), tooltip: Strings.of(context)['mktCreate'], onPressed: () => _bannersKey.currentState?.create(), icon: const Icon(Icons.add))
        : FilledButton.icon(
            key: const Key('mkt-create'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
            onPressed: () => _bannersKey.currentState?.create(),
            icon: const Icon(Icons.add),
            label: Text(Strings.of(context)['mktCreate']),
          );
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(top: phone ? 4 : 16, right: phone ? 4 : 12),
            child: Row(
              children: [
                Expanded(child: tabs),
                if (!phone) city,
                ?create,
                if (!banners && (!phone || _tab != HomeTab.blocks)) refresh,
              ],
            ),
          ),
          if (phone && _tab == HomeTab.blocks)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: ValueListenableBuilder<CityPick?>(
                      valueListenable: _cityPick,
                      builder: (context, pick, _) => Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            pick?.value == null
                                ? l['hmCommonCaption']
                                : l['hmCityCaption'].replaceAll('{city}', cityName(pick!.cities, pick.value!, l.lang)),
                            style: ZV31Text.caption.copyWith(color: z.inkMuted),
                          ),
                          if (pick != null) CityPill(pick: pick),
                        ],
                      ),
                    ),
                  ),
                  refresh,
                ],
              ),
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
