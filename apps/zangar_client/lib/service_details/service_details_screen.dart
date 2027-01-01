import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../verticals/direction_closed.dart';
import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../home/v31_widgets.dart' show V31Thumb;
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
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final ctl = _c!;
        final d = ctl.data;
        final favorite = ctl.favorite;
        final onFavorite = d == null
            ? null
            : () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
                  ZHaptics.selection();
                  ctl.toggleFavorite();
                });
        Widget round(Key key, IconData icon, String label, VoidCallback onTap, {Color? color}) => Material(
              color: z.surface.withValues(alpha: 0.94),
              shape: const CircleBorder(),
              child: IconButton(key: key, tooltip: label, onPressed: onTap, constraints: const BoxConstraints.tightFor(width: 48, height: 48), icon: Icon(icon, size: 22, color: color ?? z.ink)),
            );
        return Scaffold(
          key: const Key('service-details'),
          body: Column(children: [
            Expanded(
              child: Stack(children: [
                // The photo runs under the status bar; without data the header keeps its own row.
                Positioned.fill(child: Padding(padding: EdgeInsets.only(top: d == null ? MediaQuery.paddingOf(context).top + 56 : 0), child: _body(context, s, ctl, d))),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                      child: Row(children: [
                        round(const Key('details-back'), Icons.arrow_back_rounded, s['detailsBack'], () => Navigator.of(context).maybePop()),
                        Expanded(
                          child: Semantics(
                            header: true,
                            label: s['detailsTitle'],
                            child: d == null
                                ? ExcludeSemantics(child: Text(s['detailsTitle'], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.subtitle.copyWith(color: z.ink)))
                                : const SizedBox(height: 48),
                          ),
                        ),
                        if (d != null) ...[
                          round(const Key('details-share'), Icons.ios_share_rounded, s['detailsShare'], () => _share(s, d)),
                          const SizedBox(width: 4),
                          Semantics(
                            checked: favorite,
                            child: round(const Key('details-favorite'), favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, s['detailsFavorite'], onFavorite!, color: favorite ? z.dangerFg : null),
                          ),
                        ] else
                          const SizedBox(width: 48),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
            DecoratedBox(
              decoration: BoxDecoration(color: z.surface, boxShadow: ZV31.dockShadow),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('order-button'),
                      onPressed: d != null && d.orderAvailable && !_ordering
                          ? () => AuthGuard.require(context, reasonKey: 'authGuardOrder', action: () => _order(s, d))
                          : null,
                      child: _ordering
                          ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: z.onPrimary))
                          : Text(s['detailsOrder'], textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      });

  Widget _body(BuildContext context, Strings s, ServiceDetailsController ctl, ServiceDetails? d) {
    final z = ZV31.of(context);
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
          BenefitType.warranty => (Icons.verified_user_outlined, s['detailsWarranty'].replaceFirst('{n}', '${b.months ?? 0}')),
          BenefitType.flexibleTime => (Icons.schedule_rounded, s['detailsFlexibleTime']),
          BenefitType.transparentPrice => (Icons.credit_card_outlined, s['detailsTransparentPrice']),
        },
    ];
    final photos = d.gallery.where((g) => g.available && g.url != null).toList();
    final m = d.master;
    final price = _priceText(s, d.price);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: z.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: ZV31Text.body.copyWith(color: z.ink))),
          ]),
        );
    Widget note(Key? key, Widget child, {Color? color}) => Container(
          key: key,
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(color: color ?? z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
          child: child,
        );
    return RefreshIndicator(
      onRefresh: ctl.refresh,
      child: ListView(
        key: const Key('details-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // The shared gallery sizes its counter by the Home scale.
          LayoutBuilder(
            builder: (context, box) => ZHomeScale(
              unit: ZHomeScale.unitFor(box.maxWidth),
              child: ZServiceGallery(
                fullBleed: true,
                count: photos.length,
                placeholderLabel: s['detailsPhotoFailed'],
                onPageChanged: (i) => _prefetch(d, i),
                imageBuilder: (context, i) => CachedNetworkImage(
                  imageUrl: photos[i].url!,
                  cacheKey: photos[i].cacheKey,
                  fit: BoxFit.cover,
                  fadeInDuration: const Duration(milliseconds: 120),
                  placeholder: (_, _) => ColoredBox(color: z.surfaceAlt),
                  errorWidget: (_, _, _) => ColoredBox(color: z.surfaceAlt, child: Center(child: Icon(Icons.broken_image_outlined, size: 40, color: z.inkMuted, semanticLabel: s['detailsPhotoFailed']))),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!d.orderAvailable)
                note(const Key('details-unavailable'), Text(s['detailsUnavailable'], style: ZV31Text.bodyStrong.copyWith(color: z.warningFg)), color: z.warningBg),
              Semantics(header: true, child: Text(d.title, key: const Key('details-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
              const SizedBox(height: 8),
              Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (d.rating != null) ...[
                  Icon(Icons.star_rounded, size: 16, color: z.accent),
                  Text(ratingLabel(lang, d.rating!), style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                ],
                Text(d.reviewCount == 0 ? s['detailsNoReviews'] : '(${reviewCountLabel(lang, d.reviewCount)})', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
              if (price != null) ...[
                const SizedBox(height: 8),
                if (d.price.type == PriceType.fixed) Text(s['detailsFixedPrice'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                Text(price, key: const Key('details-price'), style: ZV31Text.title.copyWith(color: z.primary)),
              ],
              if (d.description.isNotEmpty) ...[const SizedBox(height: 12), Text(d.description, style: muted)],
              if (d.included.isNotEmpty) ...[
                const SizedBox(height: 16),
                Semantics(header: true, child: Text(s['detailsIncluded'], style: ZV31Text.section.copyWith(color: z.ink))),
                const SizedBox(height: 8),
                for (final w in d.included) line(Icons.check_rounded, w.title),
              ],
              note(
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                  Text(s['detailsPayNote'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(s['detailsPayNoteBody'], style: muted),
                ]),
              ),
              if (benefits.isNotEmpty) ...[const SizedBox(height: 12), for (final (icon, text) in benefits) line(icon, text)],
              if (m != null) ...[const SizedBox(height: 12), _master(context, s, m)],
            ]),
          ),
        ],
      ),
    );
  }

  /// The recommended master as a list row. The master profile is not opened from here: the contract gives the
  /// card no action, so it has no chevron.
  Widget _master(BuildContext context, Strings s, RecommendedMaster m) {
    final z = ZV31.of(context);
    final initials = m.name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first).join();
    final experience = experienceLabel(s.lang, m.experienceYears, s['detailsNoExperience']);
    final trade = [?m.specialty, ?experience].join(' • ');
    return Padding(
      key: const Key('master-card'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        V31Thumb(
          size: 48,
          round: true,
          fallback: Text(initials, style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
          image: m.photoUrl == null ? null : CachedNetworkImage(imageUrl: m.photoUrl!, cacheKey: m.photoCacheKey, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox.shrink()),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Row(children: [
              Flexible(child: Text(m.name, style: ZV31Text.subtitle.copyWith(color: z.ink))),
              if (m.verified) ...[const SizedBox(width: 4), Icon(Icons.verified_rounded, key: const Key('master-verified'), size: 18, color: z.primary, semanticLabel: s['detailsVerified'])],
            ]),
            if (trade.isNotEmpty) Text(trade, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (m.rating != null) ...[
                Icon(Icons.star_rounded, size: 16, color: z.accent),
                Text(ratingLabel(s.lang, m.rating!), style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ],
              Text(m.reviewCount == 0 ? s['detailsNoReviews'] : '(${m.reviewCount})', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ]),
        ),
      ]),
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
    final z = ZV31.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off_rounded, size: 56, color: z.inkMuted),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
          if (body != null) ...[const SizedBox(height: 8), Text(body!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted))],
          if (retry != null) ...[const SizedBox(height: 16), FilledButton(key: const Key('details-retry'), onPressed: retry, child: Text(retryLabel ?? ''))],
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
    final z = ZV31.of(context);
    Widget block(double h) => Container(height: h, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusCard)));
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [block(200), block(120), block(140), block(80)],
    );
  }
}
