import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import '../marketing/seen_probe.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/details_screen.dart' show openCheckout;
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatPrice;
import 'home_cards.dart';
import 'home_models.dart';
import 'master_tile.dart';
import 'section_screen.dart';
import 'v31_widgets.dart';

/// The blocks below the categories: services, masters, offers and "order again". An empty block draws nothing.
/// Popular services run as a carousel (V3.1 Home), the other blocks as lists (V3.1 Home, scrolled).
List<Widget> homeBlock(BuildContext context, HomeSection section, HomeData data) {
  final s = Strings.of(context);
  List<Widget> framed(String title, Widget body, {VoidCallback? onAll}) => [
        V31SectionHeader(title: title, action: onAll == null ? null : s['homeAll'], actionKey: Key('all-${section.key}'), onAction: onAll),
        const SizedBox(height: 4),
        body,
        const SizedBox(height: 16),
      ];
  Widget list(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: children);

  switch (section.key) {
    case 'popular' || 'seasonal' || 'recommended' || 'recent' || 'new':
      final cards = data.cardsOf(section.key).take(section.limit).toList();
      if (cards.isEmpty) return const [];
      final title = section.title ??
          s[switch (section.key) {
            'popular' => 'homePopular',
            'seasonal' => 'homeSeasonal',
            'recommended' => 'homeRecommended',
            'recent' => 'homeRecent',
            _ => 'homeNew',
          }];
      // "All" leads to the full list; offered when the block is full, so it may hold more.
      final full = section.key == 'popular' || cards.length >= section.limit;
      Widget card(HomeCard card, {bool carousel = false}) =>
          HomeServiceCard(key: Key('${section.key}-${card.id}'), card: card, carousel: carousel, onFavorite: () => toggleHomeFavorite(context, card.id));
      return framed(
        title,
        section.key == 'popular'
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [for (final c in cards) card(c, carousel: true)]),
              )
            : list([for (final c in cards) card(c)]),
        onAll: full ? () => openHomeSection(context, section.key, title) : null,
      );
    case 'masters':
      final masters = data.masters.take(section.limit).toList();
      if (masters.isEmpty) return const [];
      return framed(s['homeMasters'], list([for (final m in masters) HomeMasterTile(key: Key('master-${m.master.id}'), item: m)]));
    case 'offers':
      final offers = data.offers.take(section.limit).toList();
      if (offers.isEmpty) return const [];
      return framed(s['homeOffers'], _OfferPages(offers: offers));
    case 'repeat':
      final repeats = data.repeats.take(section.limit).toList();
      if (repeats.isEmpty) return const [];
      return framed(s['homeRepeat'], list([for (final r in repeats) _Repeat(key: Key('repeat-${r.orderId}'), item: r)]));
    default:
      return const [];
  }
}

class _OfferPages extends StatefulWidget {
  const _OfferPages({required this.offers});
  final List<HomeOffer> offers;

  @override
  State<_OfferPages> createState() => _OfferPagesState();
}

class _OfferPagesState extends State<_OfferPages> {
  final _seen = <String>{};

  void _viewed(String id) {
    if (!mounted || !_seen.add(id)) return;
    reportMarketingEvent(signedInGrowthOf(context), 'promotion_viewed', dedupeKey: 'pv:$id:${marketingDay()}', props: {'promo': id});
  }

  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final offers = widget.offers;
    return Column(children: [
      LayoutBuilder(
        builder: (context, box) => SizedBox(
          height: MediaQuery.textScalerOf(context).scale(1) * 40 + 92,
          child: PageView.builder(
            key: const Key('home-offers'),
            itemCount: offers.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final o = offers[i];
              return SeenProbe(
                key: ValueKey('seen-${o.id}'),
                onSeen: () => _viewed(o.id),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _OfferCard(
                    key: Key('offer-${o.id}'),
                    offer: o,
                    onTap: () {
                      reportMarketingEvent(signedInGrowthOf(context), 'promotion_clicked', dedupeKey: marketingEventKey('pc'), props: {'promo': o.id});
                      openHomeService(context, o.serviceId);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
      if (offers.length > 1) ...[const SizedBox(height: 12), ZCarouselDots(count: offers.length, index: _page.clamp(0, offers.length - 1))],
    ]);
  }
}

class _Repeat extends StatefulWidget {
  const _Repeat({super.key, required this.item});
  final HomeRepeat item;

  @override
  State<_Repeat> createState() => _RepeatState();
}

class _RepeatState extends State<_Repeat> {
  bool _busy = false;

  /// Straight to the checkout of the same service at today's price; when it cannot be ordered now, its page says why.
  Future<void> _again() async {
    if (_busy) return;
    _busy = true;
    final scope = ShellScope.of(context);
    final lang = Strings.of(context).lang;
    final id = widget.item.serviceId;
    try {
      final details = await scope.details.details(id, city: scope.home.citySlug, lang: lang);
      final offer = details.orderAvailable ? await scope.home.service(id) : null;
      if (!mounted) return;
      offer == null ? await openHomeService(context, id) : await openCheckout(context, offer.withPriceType(details.price.type.wire));
    } on Object {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['detailsOrderFailed'])));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final at = widget.item.orderedAt;
    final date = '${formatDayShort(s.lang, at).replaceAll('.', '')} ${at.year}';
    final z = ZV31.of(context);
    return InkWell(
      onTap: _again,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          V31Thumb(size: 40, fallback: ZCategoryIcon(iconKey: widget.item.categoryIcon, size: 22, color: z.ink)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text(widget.item.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text(s['homeRepeatDate'].replaceFirst('{date}', date), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(s['homeRepeatAction'], style: ZV31Text.label.copyWith(color: z.ink)),
          ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
        ]),
      ),
    );
  }
}

/// A special offer: the photo, "Скидка N%" tag, the service and both prices.
class _OfferCard extends StatelessWidget {
  const _OfferCard({super.key, required this.offer, required this.onTap});
  final HomeOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget tag(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: z.accentSoft, borderRadius: BorderRadius.circular(z.radiusTag)),
          child: Text(text, style: ZV31Text.microStrong.copyWith(color: z.onAccentSoft)),
        );
    return V31Card(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Stack(children: [
            V31Thumb(size: 88, image: homePhoto(offer.imageUrl, logicalWidth: 88)),
            Positioned(left: 4, top: 4, child: tag('−${offer.percent}%')),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              tag(s['homeOfferHeadline'].replaceFirst('{percent}', '${offer.percent}')),
              Text(offer.subtitle ?? s['homeOfferFor'].replaceFirst('{title}', offer.serviceTitle), maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: formatPrice(offer.priceFromTenge), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  const WidgetSpan(child: SizedBox(width: 8)),
                  TextSpan(text: formatPrice(offer.originalPriceTenge), style: ZV31Text.caption.copyWith(color: z.inkMuted, decoration: TextDecoration.lineThrough)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
