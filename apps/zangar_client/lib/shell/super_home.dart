import 'package:material_ui/material_ui.dart';
import '../auth/auth_guard.dart';
import '../marketing/growth_api.dart';
import '../marketing/seen_probe.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../checkout/scope.dart' show CheckoutScope;
import '../orders/orders_widgets.dart' show GradientPill;
import '../home/home_blocks.dart';
import '../home/home_cards.dart';
import '../home/home_controller.dart';
import '../home/home_models.dart';
import '../search/search_api.dart';
import '../search/search_screen.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/direction_closed.dart';
import '../verticals/pay_banner.dart';
import '../verticals/vertical_cards.dart';
import '../verticals/verticals_controller.dart';
import 'active_order_card.dart';
import 'city_picker_screen.dart';
import 'notifications_screen.dart';
import 'quick_category_chips.dart';
import 'scope.dart';

/// ZANGAR Client home (the approved Home design). Everything shown comes from `GET /api/v1/me/home`; favourites are saved on the server.
class SuperHome extends StatefulWidget {
  const SuperHome({super.key, required this.onOpenOrders, required this.onOpenCatalog, required this.verticals, required this.onOpenVertical, this.active = true});

  final VerticalsController verticals;
  final ValueChanged<String> onOpenVertical;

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

  /// What this Home already reported, so that rebuilds and swipes send nothing twice.
  final _reported = <String>{};

  void _reportOnce(String name, String key, [Map<String, Object> props = const {}]) {
    if (!mounted) return;
    final growth = signedInGrowthOf(context);
    if (growth != null && _reported.add(key)) reportMarketingEvent(growth, name, dedupeKey: key, props: props);
  }

  void _reportViewed() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active && _home?.data != null) _reportOnce('home_viewed', 'home:${marketingDay()}');
      });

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

  void _openService(String id) => openHomeService(context, id);

  void _openFilters() {
    final api = CheckoutScope.of(context).api;
    final search = api is SearchApi ? api as SearchApi : const NotConnectedSearchApi();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchScreen(api: search, city: _home!.citySlug, openFilters: true)));
  }

  void _banner(HomeBanner b) {
    final growth = signedInGrowthOf(context);
    reportMarketingEvent(growth, 'banner_clicked', dedupeKey: marketingEventKey('bc'), props: {'banner': b.id, 'slot': 'home'});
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final home = _home!;
    final data = home.data;
    if (widget.active && data != null) _reportViewed();
    return RealtimeRefresh(topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.review, RealtimeTopics.notification}, onRefresh: home.refreshSilently, child: LayoutBuilder(builder: (context, box) {
      final scale = ZHomeScale.unitFor(box.maxWidth);
      return ZHomeScale(
        unit: scale,
        child: Builder(builder: (context) {
          final u = context.hpx;
          // Text sizes follow the screen width; the system font scale is allowed up to 1.2 so that nothing can overflow.
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: SeenScope(active: widget.active && AuthGuard.isSignedIn(context), child: ColoredBox(
              color: c.page,
              child: RefreshIndicator(
                onRefresh: home.refresh,
                child: ListView(
                  key: const Key('super-home'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(u(32), u(14), u(32), u(30)),
                  children: [
                    ZHomeHeader(
                      cityName: home.cityName ?? '',
                      unread: (data?.unread ?? 0) + VerticalScope.of(context).unread,
                      bellLabel: s['notifications'],
                      note: s['homeNoCommission'],
                      themeLabel: s['homeTheme'],
                      onTheme: () => ShellScope.of(context).settings.setTheme(Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark),
                      onBell: _openNotifications,
                      onCity: () => openCityPicker(context),
                    ),
                    ZHomeSearchBar(hint: s['homeSearchHint'], filtersLabel: s['homeFilters'], onTap: () => widget.onOpenCatalog(focusSearch: true), onFilters: _openFilters),
                    SizedBox(height: u(28)),
                    ActiveOrderCard(refresh: data),
                    ZSectionHeader(title: home.cityName == null ? s['homeServicesTitle'] : s['homeServicesInCity'].replaceFirst('{city}', home.cityName!)),
                    SizedBox(height: u(6)),
                    VerticalCards(controller: widget.verticals, onOpen: widget.onOpenVertical),
                    SizedBox(height: u(28)),
                    PayAfterWorkBanner(onChoose: () => widget.onOpenVertical('home_services')),
                    SizedBox(height: u(34)),
                    ..._body(context, s, home, data, u),
                  ],
                ),
              ),
            )),
          );
        }),
      );
    }));
  }

  List<Widget> _body(BuildContext context, Strings s, HomeController home, HomeData? data, double Function(double) u) {
    final c = ZHomeColors.of(context);
    if (data == null) {
      final cache = home.snapshot;
      if (home.error != null) {
        final format = MaterialLocalizations.of(context);
        return [
          _ErrorBlock(failure: home.error!, onRetry: home.refresh),
          if (cache != null) ...[
            Text("${s['offlineCategories']} · ${cache.city} · ${format.formatShortDate(cache.saved)} "
                "${format.formatTimeOfDay(TimeOfDay.fromDateTime(cache.saved))}",
                style: zHomeText(size: u(26), color: c.hint)),
            for (final title in cache.titles) ListTile(title: Text(title)),
          ],
        ];
      }
      return [_Skeleton(u: u)];
    }
    return [
      if (isDirectionClosed(home.error))
        const DirectionClosedCard()
      else if (home.error != null)
        Padding(
          padding: EdgeInsets.only(bottom: u(20)),
          child: Row(key: const Key('home-stale'), children: [
            Expanded(child: Text(s['homeStale'], style: zHomeText(size: u(26), color: c.hint))),
            TextButton(onPressed: home.refresh, child: Text(s['retry'])),
          ]),
        ),
      // Control decides which blocks show and in what order.
      for (final section in data.sections)
        ...switch (section.key) {
          'banners' => _banners(data.banners.take(section.limit).toList(), u),
          'categories' => _categories(s, data.categories.take(section.limit).toList(), u),
          _ => homeBlock(context, section, data),
        },
    ];
  }

  List<Widget> _banners(List<HomeBanner> banners, double Function(double) u) {
    if (banners.isEmpty) return const [];
    final page = _page.clamp(0, banners.length - 1);
    return [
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
              return SeenProbe(
                key: ValueKey('seen-${b.id}'),
                onSeen: () => _reportOnce('banner_impression', 'bi:${b.id}:${marketingDay()}', {'banner': b.id, 'slot': 'home'}),
                child: ZPromoBanner(title: b.title, subtitle: b.subtitle, cta: b.cta, image: homePhoto(b.imageUrl, logicalWidth: box.maxWidth), onCta: () => _banner(b)),
              );
            },
          ),
        );
      }),
      SizedBox(height: u(18)),
      if (banners.length > 1) ZCarouselDots(count: banners.length, index: page),
      SizedBox(height: u(banners.length > 1 ? 14 : 8)),
    ];
  }

  /// Design V2 "quick choice": the server's categories as one scrolling row of chips.
  List<Widget> _categories(Strings s, List<HomeCategory> categories, double Function(double) u) {
    if (categories.isEmpty) return const [];
    return [
      ZSectionHeader(title: s['homeCategories'], action: s['homeAll'], actionKey: const Key('all-categories'), onAction: () => widget.onOpenCatalog()),
      SizedBox(height: u(6)),
      QuickCategoryChips(categories: categories, onOpen: (id) => widget.onOpenCatalog(category: id)),
      SizedBox(height: u(34)),
    ];
  }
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
    if (isDirectionClosed(failure)) return const DirectionClosedCard();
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
