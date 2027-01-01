import 'package:material_ui/material_ui.dart';
import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../marketing/growth_api.dart';
import '../marketing/seen_probe.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../home/direction_cards.dart';
import '../home/home_blocks.dart';
import '../home/home_categories.dart';
import '../home/home_header.dart';
import '../home/home_cards.dart';
import '../home/home_controller.dart';
import '../home/home_models.dart';
import '../ui/action_state.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/direction_closed.dart';
import '../verticals/verticals_controller.dart';
import 'active_order_card.dart';
import 'city_picker_screen.dart';
import 'notifications_screen.dart';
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
                    HomeHeader(
                      cityName: home.cityName,
                      unread: (data?.unread ?? 0) + VerticalScope.of(context).unread,
                      onBell: _openNotifications,
                      onCity: () => openCityPicker(context),
                    ),
                    const SizedBox(height: 8),
                    if (!bare) ...[
                      HomeSearch(onTap: () => widget.onOpenCatalog(focusSearch: true)),
                      const SizedBox(height: 12),
                      ActiveOrderCard(refresh: data),
                      HomeDirections(controller: widget.verticals, onOpen: widget.onOpenVertical),
                      const SizedBox(height: 12),
                    ],
                    ..._body(context, s, home, data),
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
      // Control decides which blocks show and in what order; only the category circles are held right under the
      // directions, where the frame draws them.
      for (final section in data.sections)
        if (section.key == 'categories') ..._categories(data, section),
      for (final section in data.sections)
        ...switch (section.key) {
          'banners' => _banners(data.banners.take(section.limit).toList(), u),
          'categories' => const <Widget>[],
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

  /// V3.1 "quick choice": the server's categories as round pictures with "All" last.
  List<Widget> _categories(HomeData data, HomeSection section) {
    final categories = data.categories.take(section.limit).toList();
    if (categories.isEmpty) return const [];
    return [
      HomeCategories(
        categories: categories,
        city: data.city.slug,
        refresh: data,
        onOpen: (id) => widget.onOpenCatalog(category: id),
        onAll: () => widget.onOpenCatalog(),
      ),
      const SizedBox(height: 12),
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
