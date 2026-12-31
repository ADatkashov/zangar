import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../verticals/direction_closed.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../shell/scope.dart' show ShellScope;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../service_details/strings_details.dart' show ratingLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../verticals/vertical_module.dart';
import 'favorites_tabs.dart';
import 'favorites_api.dart';
import 'favorites_controller.dart';

/// Ref 22 "Избранное": the favourite services of the signed-in user, newest first. The reference also
/// shows Masters and Discounts tabs; there is no such data in the contract, so no tab is faked here.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.api});
  final FavoritesApi api;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  FavoritesController? _ctl;
  String _lang = '';
  bool _notified = false;

  /// Code of the direction whose favourites are shown; null is home services.
  String? _vertical;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (_ctl == null) {
      _ctl = FavoritesController(widget.api)..addListener(_onCtl);
      _lang = lang;
      _ctl!.load(lang);
    } else if (lang != _lang) {
      _lang = lang;
      _ctl!.load(lang, silent: true);
    }
  }

  void _onCtl() {
    final ctl = _ctl!;
    if (ctl.removeFailed && !_notified && mounted) {
      _notified = true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['favRemoveFailed'])));
      ctl.ackRemoveFailure();
    }
    if (!ctl.removeFailed) _notified = false;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctl?.removeListener(_onCtl);
    _ctl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final ctl = _ctl!;
    final registry = VerticalScope.of(context);
    // With several directions the tabs sit above the list instead of inside it.
    final lead = registry.isEmpty ? 1 : 0;
    return Scaffold(
      key: const Key('favorites-screen'),
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: s['favTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                if (!registry.isEmpty)
                  FavoritesTabs(
                    registry: registry,
                    homeLabel: s['favServices'].replaceAll('{n}', '${ctl.items.length}'),
                    selected: _vertical,
                    onSelected: (code) => setState(() => _vertical = code),
                  ),
                Expanded(
                  child: registry.byCode(_vertical ?? '')?.favorites(context) ?? (ctl.loading && ctl.items.isEmpty && !ctl.failed
                      ? Center(key: const Key('favorites-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()))
                      : ctl.failed && (ctl.items.isEmpty || isDirectionClosed(ctl.error))
                          ? _LoadFailed(error: ctl.error, onRetry: () => ctl.load(s.lang))
                          : ctl.items.isEmpty
                              ? _CenterState(
                                  icon: Icons.favorite_border_rounded,
                                  title: s['favEmpty'],
                                  titleKey: const Key('favorites-empty'),
                                  subtitle: s['favEmptySub'],
                                )
                              : RefreshIndicator(
                                  onRefresh: () => ctl.load(s.lang, silent: true),
                                  child: ListView.separated(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.fromLTRB(u(40), u(8), u(40), u(40)),
                                    itemCount: ctl.items.length + lead,
                                    separatorBuilder: (_, _) => SizedBox(height: u(18)),
                                    itemBuilder: (context, i) {
                                      // Ref 22 tab row: only the real «Услуги» tab with its true count (Masters/Discounts have no data).
                                      if (i < lead) {
                                        return Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            key: const Key('favorites-tab-services'),
                                            padding: EdgeInsets.symmetric(horizontal: u(40), vertical: u(18)),
                                            decoration: BoxDecoration(color: ZV2.primary, borderRadius: BorderRadius.circular(u(60))),
                                            child: Text(s['favServices'].replaceAll('{n}', '${ctl.items.length}'), style: zHomeText(size: u(30), weight: FontWeight.w800, color: Colors.white)),
                                          ),
                                        );
                                      }
                                      final item = ctl.items[i - lead];
                                      return _FavoriteCard(key: Key('favorite-${item.id}'), item: item, onTap: () => openServiceDetails(context, item.id, city: ShellScope.of(context).home.citySlug), onRemove: () => ctl.remove(item.id));
                                    },
                                  ),
                                )),
                ),
              ]),
            );
          }),
        );
      }),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.error, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => isDirectionClosed(error)
      ? const Center(child: DirectionClosedCard())
      : _CenterState(icon: Icons.cloud_off_rounded, title: Strings.of(context)['favLoadFailed'], titleKey: const Key('favorites-error'), onRetry: onRetry);
}

class _CenterState extends StatelessWidget {
  const _CenterState({required this.icon, required this.title, required this.titleKey, this.subtitle, this.onRetry});
  final IconData icon;
  final String title;
  final Key titleKey;
  final String? subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: c.hint, size: u(120)),
          SizedBox(height: u(20)),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink)),
          if (subtitle != null) ...[
            SizedBox(height: u(12)),
            Text(subtitle!, textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
          ],
          if (onRetry != null) ...[
            SizedBox(height: u(24)),
            // GradientPill lives with the orders widgets; a plain retry button keeps this screen standalone.
            FilledButton(key: const Key('favorites-retry'), onPressed: onRetry, child: Text(s['retry'])),
          ],
        ]),
      ),
    );
  }
}

/// One favourite service: photo, title, description, published rating and price, and the filled heart
/// that removes it (optimistically, with rollback in the controller).
class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({super.key, required this.item, required this.onTap, required this.onRemove});
  final CatalogService item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    final url = item.imageUrl;
    final placeholder = ColoredBox(color: c.tile, child: Center(child: Icon(Icons.home_repair_service_rounded, color: c.icon, size: u(64))));
    final price = switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
    };
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.cardBorder)),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(20)),
          child: Row(children: [
            SizedBox(
              width: u(180),
              height: u(180),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(u(28)),
                child: url == null
                    ? placeholder
                    : CachedNetworkImage(imageUrl: url, cacheKey: item.imageCacheKey, fit: BoxFit.cover, placeholder: (_, _) => placeholder, errorWidget: (_, _, _) => placeholder),
              ),
            ),
            SizedBox(width: u(24)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.15)),
                if (item.description.isNotEmpty) ...[
                  SizedBox(height: u(6)),
                  Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.25)),
                ],
                SizedBox(height: u(10)),
                Row(children: [
                  if (item.rating != null) ...[
                    Icon(Icons.star_rounded, color: refStar, size: u(34)),
                    SizedBox(width: u(6)),
                    Text(ratingLabel(s.lang, item.rating!), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                    Text(' · ', style: zHomeText(size: u(28), color: c.hint)),
                  ],
                  Flexible(child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink))),
                ]),
              ]),
            ),
            IconButton(
              key: Key('favorite-remove-${item.id}'),
              tooltip: s['homeFavorite'],
              onPressed: onRemove,
              icon: Icon(Icons.favorite_rounded, color: c.accent, size: u(52)),
            ),
          ]),
        ),
      ),
    );
  }
}
