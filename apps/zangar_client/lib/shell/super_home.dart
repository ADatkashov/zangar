import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../orders/orders_widgets.dart' show GradientPill;
import '../home/home_controller.dart';
import '../home/home_models.dart';
import '../service_details/service_details_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../checkout/scope.dart';
import 'city_api.dart';
import 'city_picker_screen.dart';
import 'notifications_screen.dart';
import 'scope.dart';

/// ZANGAR Client home (the approved Home design). Everything shown comes from `GET /api/v1/me/home`; favourites are saved on the server.
class SuperHome extends StatefulWidget {
  const SuperHome({super.key, required this.onOpenOrders, required this.onOpenCatalog, this.active = true});

  /// Kept for the shell contract (the Orders tab); Home itself no longer lists orders.
  final VoidCallback onOpenOrders;
  final bool active;
  /// Opens the catalog tab: plain ("All"), on a category, or with the search field focused.
  final void Function({String? category, bool focusSearch}) onOpenCatalog;

  @override
  State<SuperHome> createState() => _SuperHomeState();
}

class _SuperHomeState extends State<SuperHome> {
  final _pages = PageController();
  int _page = 0;
  String? _loadedLang;
  HomeController? _home;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final home = ShellScope.of(context).home;
    if (_home != home) {
      _home?.removeListener(_onChange);
      _home = home..addListener(_onChange);
    }
    final lang = Strings.of(context).lang;
    // First build, and again when the language changes: the server localises titles, so the screen reloads.
    if (_loadedLang != lang) {
      _loadedLang = lang;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) home.load(lang);
      });
    }
  }

  @override
  void dispose() {
    _home?.removeListener(_onChange);
    _pages.dispose();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    final c = _home!;
    if (c.favoriteFailed) {
      c.ackFavoriteFailure();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['homeFavoriteFailed'])));
    }
    setState(() {});
  }

  void _openService(String id) => openServiceDetails(context, id, city: _home!.data?.city.slug);

  void _banner(HomeBanner b) {
    switch (b.action.type) {
      case 'category':
        widget.onOpenCatalog(category: b.action.target);
      case 'service':
        final id = b.action.target;
        if (id != null) _openService(id);
      default:
        widget.onOpenCatalog();
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
    if (mounted) await _home!.refresh(); // reading may have cleared the unread dot
  }

  Widget _image(String? url, String? cacheKey) => url == null
      ? const SizedBox.shrink()
      : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, fadeInDuration: const Duration(milliseconds: 120), placeholder: (_, _) => const SizedBox.shrink(), errorWidget: (_, _, _) => const SizedBox.shrink());

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final home = _home!;
    final data = home.data;
    return LayoutBuilder(builder: (context, box) {
      final scale = ZHomeScale.unitFor(box.maxWidth);
      return ZHomeScale(
        unit: scale,
        child: Builder(builder: (context) {
          final u = context.hpx;
          // Text sizes follow the screen width; the system font scale is allowed up to 1.2 so that nothing can overflow.
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: ColoredBox(
              color: c.page,
              child: RefreshIndicator(
                onRefresh: home.refresh,
                child: ListView(
                  key: const Key('super-home'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(u(32), u(14), u(32), u(30)),
                  children: [
                    ZHomeHeader(
                      cityName: data?.city.name ?? '',
                      unread: data?.unread ?? 0,
                      bellLabel: s['notifications'],
                      onBell: _openNotifications,
                      onCity: () => _openCityPicker(context),
                    ),
                    SizedBox(height: u(16)),
                    ZHomeSearchBar(hint: s['homeSearchHint'], filtersLabel: s['homeFilters'], onTap: () => widget.onOpenCatalog(focusSearch: true)),
                    SizedBox(height: u(34)),
                    ..._body(context, s, home, data, u),
                  ],
                ),
              ),
            ),
          );
        }),
      );
    });
  }

  Future<void> _openCityPicker(BuildContext context) async {
    final api = CheckoutScope.of(context).api;
    final citiesApi = api is CitiesApi ? api as CitiesApi : const NotConnectedCitiesApi();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CityPickerScreen(api: citiesApi, lang: Strings.of(context).lang, currentSlug: _home?.data?.city.slug),
      ),
    );
    if (changed == true) await _home?.refresh();
  }

  List<Widget> _body(BuildContext context, Strings s, HomeController home, HomeData? data, double Function(double) u) {
    final c = ZHomeColors.of(context);
    if (data == null) {
      if (home.error != null) return [_ErrorBlock(failure: home.error!, onRetry: home.refresh)];
      return [_Skeleton(u: u)];
    }
    final banners = data.banners;
    final categories = data.categories;
    final page = _page.clamp(0, banners.isEmpty ? 0 : banners.length - 1);
    return [
      if (home.error != null)
        Padding(
          padding: EdgeInsets.only(bottom: u(20)),
          child: Row(key: const Key('home-stale'), children: [
            Expanded(child: Text(s['homeStale'], style: zHomeText(size: u(26), color: c.hint))),
            TextButton(onPressed: home.refresh, child: Text(s['retry'])),
          ]),
        ),
      if (banners.isNotEmpty) ...[
        LayoutBuilder(builder: (context, box) {
          return SizedBox(
            height: box.maxWidth * 342 / 823,
            child: PageView.builder(
              key: const Key('home-banners'),
              controller: _pages,
              itemCount: banners.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final b = banners[i];
                return ZPromoBanner(title: b.title, subtitle: b.subtitle, cta: b.cta, image: b.imageUrl == null ? null : _image(b.imageUrl, Uri.tryParse(b.imageUrl!)?.path), onCta: () => _banner(b));
              },
            ),
          );
        }),
        SizedBox(height: u(18)),
        if (banners.length > 1) ZCarouselDots(count: banners.length, index: page),
        SizedBox(height: u(banners.length > 1 ? 12 : 26)),
      ],
      if (categories.isNotEmpty) ...[
        ZSectionHeader(title: s['homeCategories'], action: s['homeAll'], actionKey: const Key('all-categories'), onAction: () => widget.onOpenCatalog()),
        SizedBox(height: u(18)),
        for (var i = 0; i < categories.length; i += 4) ...[
          if (i > 0) SizedBox(height: u(19)),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 4; j++) ...[
                if (j > i) SizedBox(width: u(17)),
                Expanded(
                  child: j < categories.length
                      ? ZCategoryTile(
                          key: Key('category-tile-${categories[j].id}'),
                          iconKey: categories[j].icon,
                          title: categories[j].title,
                          onTap: () => widget.onOpenCatalog(category: categories[j].id),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ]),
          ),
        ],
        SizedBox(height: u(38)),
      ],
      ZSectionHeader(title: s['homePopular']),
      SizedBox(height: u(22)),
      if (data.popular.isEmpty)
        Container(
          key: const Key('popular-empty'),
          padding: EdgeInsets.all(u(30)),
          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(30))),
          child: Text(s['homeEmptyPopular'], textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.hint)),
        )
      else
        for (var i = 0; i < data.popular.length; i += 2) ...[
          if (i > 0) SizedBox(height: u(18)),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) SizedBox(width: u(18)),
                Expanded(
                  child: j < data.popular.length
                      ? _card(context, s, home, data.popular[j])
                      : const SizedBox.shrink(),
                ),
              ],
            ]),
          ),
        ],
    ];
  }

  Widget _card(BuildContext context, Strings s, HomeController home, PopularService p) => ZPopularCard(
        key: Key('popular-${p.id}'),
        title: p.title,
        price: switch (p.priceType) {
          'fixed' => formatPrice(p.priceFromTenge),
          'negotiable' => s['detailsPriceNegotiable'],
          'after_diagnostics' => s['detailsPriceDiagnostics'],
          _ => '${s['priceFrom']} ${formatPrice(p.priceFromTenge)}',
        },
        favorite: p.favorite,
        favoriteLabel: s['homeFavorite'],
        image: p.imageUrl == null ? null : _image(p.imageUrl, p.imageCacheKey),
        onFavorite: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
          ZHaptics.selection();
          home.toggleFavorite(p.id);
        }),
        onOpen: () => _openService(p.id),
      );
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.failure, required this.onRetry});
  final Object failure;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final notConnected = failure is ContractUnavailable;
    // Ref 49: a transport failure (no HTTP status, not the unprovisioned seam) is shown as the offline state.
    if (!notConnected && failure is! BookingApiException) {
      return Padding(
        key: const Key('home-error'),
        padding: EdgeInsets.symmetric(horizontal: u(40), vertical: u(60)),
        child: Column(children: [
          Container(width: u(320), height: u(320), decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle), child: Icon(Icons.wifi_off_rounded, size: u(160), color: c.accent)),
          SizedBox(height: u(48)),
          Text(s['offlineTitle'], textAlign: TextAlign.center, style: zHomeText(size: u(48), weight: FontWeight.w800, color: c.ink, height: 1.2)),
          SizedBox(height: u(16)),
          Text(s['offlineBody'], textAlign: TextAlign.center, style: zHomeText(size: u(32), color: c.ink.withValues(alpha: 0.75), height: 1.35)),
          SizedBox(height: u(48)),
          SizedBox(width: double.infinity, child: GradientPill(key: const Key('home-retry'), label: s['retry'], icon: Icons.refresh_rounded, onPressed: onRetry)),
        ]),
      );
    }
    return Container(
      key: const Key('home-error'),
      padding: EdgeInsets.all(u(40)),
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(30))),
      child: Column(children: [
        Icon(Icons.cloud_off_rounded, size: u(80), color: c.accent),
        SizedBox(height: u(18)),
        Text(notConnected ? s['homeNotConnected'] : s['homeLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
        SizedBox(height: u(10)),
        Text(s['homeLoadFailedBody'], textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.hint)),
        SizedBox(height: u(26)),
        FilledButton(key: const Key('home-retry'), onPressed: onRetry, child: Text(s['retry'])),
      ]),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.u});
  final double Function(double) u;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    Widget block(double h, double r) => Container(height: u(h), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(r))));
    return Column(key: const Key('home-loading'), children: [
      block(342, 40),
      SizedBox(height: u(60)),
      for (var r = 0; r < 2; r++) ...[
        Row(children: [for (var i = 0; i < 4; i++) ...[if (i > 0) SizedBox(width: u(17)), Expanded(child: block(160, 30))]]),
        SizedBox(height: u(19)),
      ],
      SizedBox(height: u(30)),
      Row(children: [Expanded(child: block(295, 36)), SizedBox(width: u(18)), Expanded(child: block(295, 36))]),
    ]);
  }
}
