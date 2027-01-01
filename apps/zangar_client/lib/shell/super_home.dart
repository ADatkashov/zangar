import 'package:material_ui/material_ui.dart';
import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../marketing/growth_api.dart';
import '../marketing/seen_probe.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../checkout/scope.dart' show CheckoutScope;
import '../home/home_blocks.dart';
import '../home/home_cards.dart';
import '../home/v31_widgets.dart' show V31SectionHeader;
import '../home/home_controller.dart';
import '../home/home_models.dart';
import '../search/search_api.dart';
import '../search/search_screen.dart';
import '../ui/action_state.dart';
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
  Widget build(BuildContext context) => AccountTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final home = _home!;
    final data = home.data;
    final bare = data == null && home.snapshot == null && !isDirectionClosed(home.error);
    if (widget.active && data != null) _reportViewed();
    return RealtimeRefresh(topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.review, RealtimeTopics.notification}, onRefresh: home.refreshSilently, child: LayoutBuilder(builder: (context, box) {
      // The shared direction cards and banner still size themselves by the Home scale.
      return ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: Builder(builder: (context) {
          // The system font scale is allowed up to 1.2 so that nothing can overflow.
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: SeenScope(active: widget.active && AuthGuard.isSignedIn(context), child: ColoredBox(
              color: z.bg,
              child: RefreshIndicator(
                onRefresh: home.refresh,
                child: ListView(
                  key: const Key('super-home'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    _HomeHeader(
                      cityName: home.cityName,
                      unread: (data?.unread ?? 0) + VerticalScope.of(context).unread,
                      onBell: _openNotifications,
                      onCity: () => openCityPicker(context),
                    ),
                    const SizedBox(height: 8),
                    if (!bare) ...[
                      _HomeSearch(onTap: () => widget.onOpenCatalog(focusSearch: true), onFilters: _openFilters),
                      const SizedBox(height: 12),
                      ActiveOrderCard(refresh: data),
                      VerticalCards(controller: widget.verticals, onOpen: widget.onOpenVertical),
                      const SizedBox(height: 16),
                    ],
                    ..._body(context, s, home, data),
                    if (!bare) PayAfterWorkBanner(onChoose: () => widget.onOpenVertical('home_services')),
                  ],
                ),
              ),
            )),
          );
        }),
      );
    }));
  }

  List<Widget> _body(BuildContext context, Strings s, HomeController home, HomeData? data) {
    final u = context.hpx;
    final c = ZV31.of(context);
    if (data == null) {
      final cache = home.snapshot;
      if (home.error != null) {
        final format = MaterialLocalizations.of(context);
        return [
          _ErrorBlock(failure: home.error!, onRetry: home.refresh),
          if (cache != null) ...[
            Text("${s['offlineCategories']} · ${cache.city} · ${format.formatShortDate(cache.saved)} "
                "${format.formatTimeOfDay(TimeOfDay.fromDateTime(cache.saved))}",
                style: ZV31Text.caption.copyWith(color: c.inkMuted)),
            for (final title in cache.titles) ListTile(title: Text(title)),
          ],
        ];
      }
      return const [_Skeleton(), SizedBox(height: 16)];
    }
    return [
      if (isDirectionClosed(home.error))
        const DirectionClosedCard()
      else if (home.error != null)
        Padding(
          padding: EdgeInsets.only(bottom: u(20)),
          child: Row(key: const Key('home-stale'), children: [
            Expanded(child: Text(s['homeStale'], style: ZV31Text.caption.copyWith(color: c.inkMuted))),
            TextButton(onPressed: home.refresh, child: Text(s['retry'])),
          ]),
        ),
      // Control decides which blocks show and in what order.
      for (final section in data.sections)
        ...switch (section.key) {
          'banners' => _banners(data.banners.take(section.limit).toList(), u),
          'categories' => _categories(s, data.categories.take(section.limit).toList()),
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

  /// V3.1 "quick choice": the server's categories as round tiles with "All" last.
  List<Widget> _categories(Strings s, List<HomeCategory> categories) {
    if (categories.isEmpty) return const [];
    return [
      V31SectionHeader(title: s['homeCategories']),
      const SizedBox(height: 4),
      QuickCategoryChips(categories: categories, onOpen: (id) => widget.onOpenCatalog(category: id), allLabel: s['homeAll'], onAll: () => widget.onOpenCatalog()),
      const SizedBox(height: 16),
    ];
  }
}

/// V3.1 Home header: the logo, the city and the bell with its unread dot. The theme is chosen in Settings.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.cityName, required this.unread, required this.onBell, required this.onCity});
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

/// V3.1 search field of Home: tapping it opens the catalog search; the sliders open the search filters.
class _HomeSearch extends StatelessWidget {
  const _HomeSearch({required this.onTap, required this.onFilters});
  final VoidCallback onTap;
  final VoidCallback onFilters;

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
            padding: const EdgeInsets.only(left: 18, right: 4),
            child: Row(children: [
              ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink),
              const SizedBox(width: 14),
              Expanded(child: Text(s['homeSearchHint'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.body.copyWith(color: z.inkMuted))),
              IconButton(
                key: const Key('home-filters'),
                tooltip: s['homeFilters'],
                onPressed: onFilters,
                icon: ZV31Icon(ZV31Glyph.filter, size: 22, color: z.primary),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.failure, required this.onRetry});
  final Object failure;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (isDirectionClosed(failure)) return const DirectionClosedCard();
    final notConnected = failure is ContractUnavailable;
    // A transport failure (no HTTP status, not the unprovisioned seam) is the offline state (V3.1 127:104674),
    // anything else the load error (127:104643).
    final offline = !notConnected && failure is! BookingApiException;
    return ActionState(
      key: const Key('home-error'),
      glyph: offline ? ZV31Glyph.wifiOff : ZV31Glyph.alert,
      title: s[offline ? 'offlineTitle' : (notConnected ? 'homeNotConnected' : 'homeLoadFailed')],
      body: s[offline ? 'offlineBody' : 'homeLoadFailedBody'],
      action: s['retry'],
      actionKey: const Key('home-retry'),
      onAction: onRetry,
    );
  }
}

/// V3.1 127:104636: still blocks under the header while the home screen loads.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final label = Strings.of(context)['rvSending'];
    return Column(key: const Key('home-loading'), spacing: 12, children: [ZV31Skeleton(label: label), ZV31Skeleton(label: label, rows: 2)]);
  }
}
