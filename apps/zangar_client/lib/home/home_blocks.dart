import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import '../marketing/seen_probe.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/details_screen.dart' show openCheckout;
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort;
import 'home_cards.dart';
import 'home_models.dart';
import 'master_tile.dart';
import 'section_screen.dart';

/// The blocks below the categories: services, masters, offers and "order again". An empty block draws nothing.
List<Widget> homeBlock(BuildContext context, HomeSection section, HomeData data) {
  final s = Strings.of(context);
  final u = context.hpx;
  List<Widget> framed(String title, Widget body, {VoidCallback? onAll}) => [
        ZSectionHeader(title: title, action: onAll == null ? null : s['homeAll'], actionKey: Key('all-${section.key}'), onAction: onAll),
        SizedBox(height: u(6)),
        body,
        SizedBox(height: u(28)),
      ];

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
      return framed(
        title,
        ZCardGrid(children: [
          for (final card in cards) HomeServiceCard(key: Key('${section.key}-${card.id}'), card: card, onFavorite: () => toggleHomeFavorite(context, card.id)),
        ]),
        onAll: full ? () => openHomeSection(context, section.key, title) : null,
      );
    case 'masters':
      final masters = data.masters.take(section.limit).toList();
      if (masters.isEmpty) return const [];
      return framed(s['homeMasters'], ZCardGrid(children: [for (final m in masters) HomeMasterTile(key: Key('master-${m.master.id}'), item: m)]));
    case 'offers':
      final offers = data.offers.take(section.limit).toList();
      if (offers.isEmpty) return const [];
      return framed(s['homeOffers'], _OfferPages(offers: offers));
    case 'repeat':
      final repeats = data.repeats.take(section.limit).toList();
      if (repeats.isEmpty) return const [];
      return framed(
        s['homeRepeat'],
        Column(children: [
          for (var i = 0; i < repeats.length; i++) ...[if (i > 0) SizedBox(height: u(16)), _Repeat(key: Key('repeat-${repeats[i].orderId}'), item: repeats[i])],
        ]),
      );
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
    final s = Strings.of(context);
    final u = context.hpx;
    final offers = widget.offers;
    return Column(children: [
      LayoutBuilder(
        builder: (context, box) => SizedBox(
          height: box.maxWidth / 3.9 < 104 ? 104 : box.maxWidth / 3.9,
          child: PageView.builder(
            key: const Key('home-offers'),
            itemCount: offers.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final o = offers[i];
              return SeenProbe(
                key: ValueKey('seen-${o.id}'),
                onSeen: () => _viewed(o.id),
                child: ZOfferBanner(
                key: Key('offer-${o.id}'),
                headline: s['homeOfferHeadline'].replaceFirst('{percent}', '${o.percent}'),
                subtitle: o.subtitle ?? s['homeOfferFor'].replaceFirst('{title}', o.serviceTitle),
                cta: s['homeOfferMore'],
                badge: '−${o.percent}%',
                image: homePhoto(o.imageUrl, logicalWidth: 160),
                onTap: () {
                  reportMarketingEvent(signedInGrowthOf(context), 'promotion_clicked', dedupeKey: marketingEventKey('pc'), props: {'promo': o.id});
                  openHomeService(context, o.serviceId);
                },
              ));
            },
          ),
        ),
      ),
      if (offers.length > 1) ...[SizedBox(height: u(16)), ZCarouselDots(count: offers.length, index: _page.clamp(0, offers.length - 1))],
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
    return ZRepeatCard(
      title: widget.item.title,
      subtitle: s['homeRepeatDate'].replaceFirst('{date}', date),
      action: s['homeRepeatAction'],
      iconKey: widget.item.categoryIcon,
      onAction: _again,
    );
  }
}
