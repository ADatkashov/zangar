import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/service_details_screen.dart';
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'v31_widgets.dart';
import 'home_models.dart';

/// Lets screenshot tests show pictures without a network. Null in the app.
@visibleForTesting
ImageProvider Function(String url)? debugHomePhotos;

/// A server photo decoded at the size it is shown, so long scrolls stay light on memory. Null without a URL: the card draws
/// its neutral placeholder (no stock picture is invented).
Widget? homePhoto(String? url, {double logicalWidth = 220}) => url == null
    ? null
    : debugHomePhotos != null
        ? Image(image: debugHomePhotos!(url), fit: BoxFit.cover)
        : Builder(
        builder: (context) => CachedNetworkImage(
          imageUrl: url,
          cacheKey: imageCacheKeyOf(url),
          fit: BoxFit.cover,
          memCacheWidth: (logicalWidth * MediaQuery.devicePixelRatioOf(context)).round(),
          fadeInDuration: const Duration(milliseconds: 120),
          placeholder: (_, _) => const SizedBox.shrink(),
          errorWidget: (_, _, _) => const SizedBox.shrink(),
        ),
      );

/// The same picture as an [ImageProvider], for widgets that take one (the shared avatar).
ImageProvider? homeImage(String? url) => url == null ? null : debugHomePhotos?.call(url) ?? CachedNetworkImageProvider(url, cacheKey: imageCacheKeyOf(url));

String homePriceText(Strings s, String priceType, int tenge) => switch (priceType) {
      'fixed' => formatPrice(tenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(tenge)),
    };

/// Opens a service and reloads Home afterwards, so "recently viewed" and favourites are current.
Future<void> openHomeService(BuildContext context, String serviceId) async {
  final home = ShellScope.of(context).home;
  await openServiceDetails(context, serviceId, city: home.citySlug);
  await home.refresh();
}

/// The service card: a list card with a favourite heart (the "All" lists and the master profile), or with
/// [carousel] the 232 px `V3/ServiceCard` of the popular row, which the frame draws without a heart.
class HomeServiceCard extends StatelessWidget {
  const HomeServiceCard({super.key, required this.card, this.onFavorite, this.onOpen, this.carousel = false});
  final HomeCard card;
  final VoidCallback? onFavorite;
  final VoidCallback? onOpen;
  final bool carousel;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final open = onOpen ?? () => openHomeService(context, card.id);
        final price = Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(homePriceText(s, card.priceType, card.priceFromTenge), style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          if (card.originalPriceTenge != null) Text(formatPrice(card.originalPriceTenge!), style: ZV31Text.caption.copyWith(color: z.inkMuted, decoration: TextDecoration.lineThrough)),
        ]);
        if (!carousel) {
          final heart = V31Heart(key: const Key('favorite-toggle'), favorite: card.favorite, label: s['homeFavorite'], onTap: onFavorite, disc: false);
          return V31ItemCard(thumb: V31Thumb(image: homePhoto(card.imageUrl, logicalWidth: 88)), title: card.title, price: price, trailing: heart, onTap: open);
        }
        return SizedBox(
          width: 232,
          child: V31Card(
            onTap: open,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 112,
                child: Stack(fit: StackFit.expand, children: [
                  ColoredBox(color: z.surfaceAlt),
                  Icon(Icons.home_repair_service_outlined, size: 36, color: z.inkMuted),
                  ?homePhoto(card.imageUrl, logicalWidth: 232),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                  Text(card.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  price,
                ]),
              ),
            ]),
          ),
        );
      });
}

/// Saves a favourite from a card; a guest is asked to sign in first.
void toggleHomeFavorite(BuildContext context, String serviceId, {bool? current}) => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
      ZHaptics.selection();
      ShellScope.of(context).home.toggleFavorite(serviceId, current: current);
    });
