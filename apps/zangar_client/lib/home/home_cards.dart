import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/service_details_screen.dart';
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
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

/// The one service card of every block.
class HomeServiceCard extends StatelessWidget {
  const HomeServiceCard({super.key, required this.card, required this.onFavorite, this.onOpen});
  final HomeCard card;
  final VoidCallback onFavorite;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ZPopularCard(
      title: card.title,
      price: homePriceText(s, card.priceType, card.priceFromTenge),
      oldPrice: card.originalPriceTenge == null ? null : formatPrice(card.originalPriceTenge!),
      favorite: card.favorite,
      favoriteLabel: s['homeFavorite'],
      image: homePhoto(card.imageUrl),
      onFavorite: onFavorite,
      onOpen: onOpen ?? () => openHomeService(context, card.id),
    );
  }
}

/// Saves a favourite from a card; a guest is asked to sign in first.
void toggleHomeFavorite(BuildContext context, String serviceId, {bool? current}) => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
      ZHaptics.selection();
      ShellScope.of(context).home.toggleFavorite(serviceId, current: current);
    });
