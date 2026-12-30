import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../verticals/direction_closed.dart';
import '../auth/auth_guard.dart';
import '../marketing/growth_api.dart';
import '../shell/scope.dart';
import '../checkout/details_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'details_controller.dart';
import 'details_models.dart';
import 'share.dart';
import 'strings_details.dart';

/// Opens the details of one real service (a server `serviceId`) for the selected [city]. The same screen serves every category and service.
Future<void> openServiceDetails(BuildContext context, String serviceId, {String? city}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ServiceDetailsScreen(serviceId: serviceId, city: city)));

/// Client screen 3: service details (gallery, price, rating, benefits, included works, recommended master, pinned order button).
/// All content is loaded from `GET /api/v1/me/catalog/services/{id}`; this widget only presents it.
class ServiceDetailsScreen extends StatefulWidget {
  const ServiceDetailsScreen({super.key, required this.serviceId, this.city, this.share});
  final String serviceId;
  final String? city;
  final ShareText? share;

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  ServiceDetailsController? _c;
  String? _lang;
  bool _ordering = false;
  bool _refreshFailureShown = false;
  bool _popping = false;
  bool _prefetched = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ShellScope.of(context);
    _c ??= ServiceDetailsController(api: scope.details, home: scope.home, serviceId: widget.serviceId, city: widget.city)..addListener(_onChange);
    final lang = Strings.of(context).lang;
    if (_lang != lang) {
      _lang = lang;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c!.load(lang);
      });
    }
  }

  @override
  void dispose() {
    _c?.removeListener(_onChange);
    _c?.dispose();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    final c = _c!;
    if (c.expired && !_popping) {
      _popping = true; // signed out: this screen belongs to the previous account
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
    if (c.error != null && c.data != null && !_refreshFailureShown) {
      _refreshFailureShown = true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['detailsRefreshFailed'])));
    }
    if (c.error == null) _refreshFailureShown = false;
    if (c.data != null && !_prefetched) {
      _prefetched = true;
      _prefetch(c.data!, 0);
      if (AuthGuard.isSignedIn(context)) {
        final day = DateTime.now().toIso8601String().substring(0, 10);
        reportMarketingEvent(growthApiOf(context), 'service_viewed', dedupeKey: 'sv:${widget.serviceId}:$day', props: {'service': widget.serviceId});
      }
    }
    setState(() {});
  }

  /// Warms the image cache for the photo before and after [index], so a swipe never shows an empty frame.
  void _prefetch(ServiceDetails d, int index) {
    final shown = d.gallery.where((g) => g.available && g.url != null).toList();
    for (final i in [index - 1, index, index + 1]) {
      if (i < 0 || i >= shown.length) continue;
      final g = shown[i];
      precacheImage(CachedNetworkImageProvider(g.url!, cacheKey: g.cacheKey), context, onError: (_, _) {});
    }
  }

  String? _priceText(Strings s, ServicePrice p) => switch (p.type) {
        PriceType.fixed => p.amount == null ? null : formatPrice(p.amount!),
        PriceType.from => p.amount == null ? null : s['priceFrom'].replaceAll('{p}', formatPrice(p.amount!)),
        PriceType.negotiable => s['detailsPriceNegotiable'],
        PriceType.afterDiagnostics => s['detailsPriceDiagnostics'],
      };

  Future<void> _share(Strings s, ServiceDetails d) async {
    // No public service links exist yet, so the text carries the real title and price instead of an address that would not open.
    final price = _priceText(s, d.price);
    final text = [d.title, ?price, 'ZANGAR'].join(' — ');
    try {
      await shareFrom(context, widget.share, text, d.title);
    } on Object {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['detailsShareFailed'])));
    }
  }

  /// Opens the order checkout for this service. Nothing is created here and no master is assigned: the user picks the time and address and
  /// confirms in the checkout steps.
  Future<void> _order(Strings s, ServiceDetails d) async {
    if (_ordering || !d.orderAvailable) return;
    setState(() => _ordering = true);
    try {
      final offer = await ShellScope.of(context).home.service(d.id);
      // A session that expired meanwhile already scheduled this screen's pop; pushing booking now would get that pop instead.
      if (!mounted || _c!.expired) return;
      reportMarketingEvent(growthApiOf(context), 'booking_started', dedupeKey: 'bs:${d.id}:${DateTime.now().microsecondsSinceEpoch}', props: {'service': d.id});
      await openCheckout(context, offer.withPriceType(d.price.type.wire));
    } on Object {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['detailsOrderFailed'])));
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final ctl = _c!;
    final d = ctl.data;
    return Scaffold(
      key: const Key('service-details'),
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                Expanded(
                  child: Stack(children: [
                    // Without data the header keeps its own row; over the photo it floats.
                    Positioned.fill(child: Padding(padding: EdgeInsets.only(top: d == null ? u(112) : 0), child: _body(context, s, ctl, d, u))),
                    Positioned(left: 0, right: 0, top: 0, child: ZServiceDetailsHeader(
                  floating: d != null,
                  title: s['detailsTitle'],
                  favorite: ctl.favorite,
                  backLabel: s['detailsBack'],
                  favoriteLabel: s['detailsFavorite'],
                  shareLabel: s['detailsShare'],
                  onBack: () => Navigator.of(context).maybePop(),
                  onFavorite: d == null
                      ? null
                      : () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () { ZHaptics.selection(); ctl.toggleFavorite(); }),
                  onShare: d == null ? null : () => _share(s, d),
                )),
                  ]),
                ),
                ZServiceOrderBar(
                  label: s['detailsOrder'],
                  price: d == null ? null : _priceText(s, d.price),
                  priceCaption: d?.price.type == PriceType.fixed ? s['detailsFixedPrice'] : null,
                  busy: _ordering,
                  onPressed: d != null && d.orderAvailable
                      ? () => AuthGuard.require(context, reasonKey: 'authGuardOrder', action: () => _order(s, d))
                      : null,
                ),
              ]),
            );
          }),
        );
      }),
    );
  }

  Widget _body(BuildContext context, Strings s, ServiceDetailsController ctl, ServiceDetails? d, double Function(double) u) {
    final c = ZHomeColors.of(context);
    if (d == null) {
      if (ctl.notFound) return _Message(key: const Key('details-not-found'), title: s['detailsNotFound'], body: null, retry: null);
      if (isDirectionClosed(ctl.error)) return const Center(child: DirectionClosedCard());
      if (ctl.error != null) return _Message(key: const Key('details-error'), title: s['detailsLoadFailed'], body: s['detailsLoadFailedBody'], retry: ctl.refresh, retryLabel: s['retry']);
      return const _Skeleton(key: Key('details-skeleton'));
    }
    final lang = s.lang;
    final benefits = [
      for (final b in d.benefits)
        switch (b.type) {
          BenefitType.warranty => ZBenefit(Icons.verified_user_outlined, s['detailsWarranty'].replaceFirst('{n}', '${b.months ?? 0}')),
          BenefitType.flexibleTime => ZBenefit(Icons.schedule_rounded, s['detailsFlexibleTime']),
          BenefitType.transparentPrice => ZBenefit(Icons.credit_card_outlined, s['detailsTransparentPrice']),
        },
    ];
    final photos = d.gallery.where((g) => g.available && g.url != null).toList();
    final m = d.master;
    return RefreshIndicator(
      color: c.accent,
      onRefresh: ctl.refresh,
      child: ListView(
        key: const Key('details-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: u(32)),
        children: [
          ZServiceHero(gallery: ZServiceGallery(
            fullBleed: true,
            count: photos.length,
            placeholderLabel: s['detailsPhotoFailed'],
            onPageChanged: (i) => _prefetch(d, i),
            imageBuilder: (context, i) => CachedNetworkImage(
              imageUrl: photos[i].url!,
              cacheKey: photos[i].cacheKey,
              fit: BoxFit.cover,
              fadeInDuration: const Duration(milliseconds: 120),
              placeholder: (_, _) => ColoredBox(color: c.tile),
              errorWidget: (_, _, _) => ColoredBox(color: c.tile, child: Center(child: Icon(Icons.broken_image_outlined, size: u(72), color: c.hint, semanticLabel: s['detailsPhotoFailed']))),
            ),
          )),
          Padding(padding: EdgeInsets.symmetric(horizontal: u(26)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!d.orderAvailable) ...[
            SizedBox(height: u(20)),
            Container(
              key: const Key('details-unavailable'),
              padding: EdgeInsets.all(u(24)),
              decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(u(28))),
              child: Text(s['detailsUnavailable'], style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink, height: 1.3)),
            ),
          ],
          ZServiceInfoCard(
            title: d.title,
            description: d.description,
            price: null,
            badges: [?d.categoryTitle, if (d.price.type == PriceType.fixed) s['detailsFixedPrice']],
            rating: ZServiceRating(
              rating: d.rating == null ? null : ratingLabel(lang, d.rating!),
              reviews: d.reviewCount == 0 ? s['detailsNoReviews'] : reviewCountLabel(lang, d.reviewCount),
              parenthesize: d.reviewCount > 0,
            ),
            footer: benefits.isEmpty ? null : ZBenefitsRow(items: benefits),
          ),
          SizedBox(height: u(16)),
          ZServiceNote(title: s['detailsPayNote'], body: s['detailsPayNoteBody']),
          if (d.included.isNotEmpty) ...[
            SizedBox(height: u(16)),
            ZIncludedCard(title: s['detailsIncluded'], items: [for (final w in d.included) w.title]),
          ],
          if (m != null) ...[
            SizedBox(height: u(16)),
            ZMasterCard(
              name: m.name,
              verified: m.verified,
              verifiedLabel: s['detailsVerified'],
              specialty: m.specialty,
              experience: experienceLabel(lang, m.experienceYears, s['detailsNoExperience']),
              photo: m.photoUrl == null
                  ? null
                  : CachedNetworkImage(imageUrl: m.photoUrl!, cacheKey: m.photoCacheKey, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox.shrink()),
              rating: ZServiceRating(
                rating: m.rating == null ? null : ratingLabel(lang, m.rating!),
                reviews: m.reviewCount == 0 ? s['detailsNoReviews'] : '${m.reviewCount}',
                parenthesize: m.reviewCount > 0,
                size: 32,
              ),
              // The master profile screen does not exist yet (its design is supplied separately), so the card is not a dead link.
              onTap: null,
            ),
          ],
          ])),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({super.key, required this.title, required this.body, required this.retry, this.retryLabel});
  final String title;
  final String? body;
  final Future<void> Function()? retry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(u(48)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off_rounded, size: u(96), color: c.hint),
          SizedBox(height: u(24)),
          Text(title, textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.25)),
          if (body != null) ...[
            SizedBox(height: u(12)),
            Text(body!, textAlign: TextAlign.center, style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
          ],
          if (retry != null) ...[
            SizedBox(height: u(28)),
            FilledButton(key: const Key('details-retry'), onPressed: retry, child: Text(retryLabel ?? '')),
          ],
        ]),
      ),
    );
  }
}

/// Placeholder blocks with the shape of the final layout while the first load runs.
class _Skeleton extends StatelessWidget {
  const _Skeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    Widget block(double h, {double r = 36}) => Container(height: u(h), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(r))));
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(u(26), u(8), u(26), u(32)),
      children: [
        AspectRatio(aspectRatio: 836 / 425, child: DecoratedBox(decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(34))))),
        block(330),
        SizedBox(height: u(22)),
        block(320),
        SizedBox(height: u(22)),
        block(215),
      ],
    );
  }
}
