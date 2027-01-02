import 'dart:async' show unawaited;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../verticals/direction_closed.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../home/master_screen.dart' show openMaster;
import '../search/search_cards.dart' show searchRating;
import '../search/search_models.dart' show CatalogMaster;
import '../shell/scope.dart' show ShellScope;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../verticals/vertical_module.dart';
import 'favorites_tabs.dart';
import 'favorites_api.dart';
import 'favorites_controller.dart';

/// Favourites (V3.1 127:104328): the signed-in user's services and masters, newest mark first, and each other
/// direction's own tab (the frame draws none for them).
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.api, this.city});
  final FavoritesApi api;

  /// The city the masters are listed for; the profile's city when null.
  final String? city;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  FavoritesController? _ctl;

  /// Loaded when its tab is first opened.
  FavoriteMastersController? _masters;
  String _lang = '';

  /// The selected tab: null is services, [favoritesMasters], or a direction's code.
  String? _tab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (_ctl == null) {
      _ctl = FavoritesController(widget.api);
      _listen(_ctl!, 'favRemoveFailed');
      _lang = lang;
      _ctl!.load(lang);
      final modules = VerticalScope.of(context).modules;
      // After the frame: a module may notify as soon as it is asked.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final m in modules) {
          unawaited(m.loadFavorites());
        }
      });
    } else if (lang != _lang) {
      _lang = lang;
      _ctl!.load(lang, silent: true);
      _masters?.load(lang, silent: true);
    }
  }

  void _listen(FavoriteList<Object> list, String failedKey) {
    list.addListener(() {
      if (!mounted) return;
      if (list.removeFailed) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)[failedKey])));
        list.ackRemoveFailure();
      }
      setState(() {});
    });
  }

  void _select(String? tab) {
    if (tab == favoritesMasters && _masters == null) {
      _masters = FavoriteMastersController(widget.api, city: widget.city);
      _listen(_masters!, 'favRemoveMasterFailed');
      _masters!.load(_lang);
    }
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    _ctl?.dispose();
    _masters?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final registry = VerticalScope.of(context);
    return AccountTheme(
      builder: (_) => Scaffold(
        key: const Key('favorites-screen'),
        body: Column(children: [
          AccountHeader(title: s['favTitle'], backLabel: s['detailsBack']),
          FavoritesTabs(registry: registry, homeLabel: s['favServicesTab'], selected: _tab, onSelected: _select),
          Expanded(child: _tab == favoritesMasters ? _mastersTab(s) : registry.byCode(_tab ?? '')?.favorites(context) ?? _servicesTab(s)),
        ]),
      ),
    );
  }

  Widget _servicesTab(Strings s) => _list<CatalogService>(
        s,
        _ctl!,
        emptySub: s['favEmptySub'],
        row: (item) {
          final price = switch (item.priceType) {
            'fixed' => formatPrice(item.priceFromTenge),
            'negotiable' => s['detailsPriceNegotiable'],
            'after_diagnostics' => s['detailsPriceDiagnostics'],
            _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
          };
          return _FavoriteRow(
            key: Key('favorite-${item.id}'),
            removeKey: Key('favorite-remove-${item.id}'),
            title: item.title,
            subtitle: price,
            imageUrl: item.imageUrl,
            imageCacheKey: item.imageCacheKey,
            icon: Icons.home_repair_service_outlined,
            onTap: () => openServiceDetails(context, item.id, city: ShellScope.of(context).home.citySlug),
            onRemove: () => _ctl!.remove(item.id),
          );
        },
      );

  Widget _mastersTab(Strings s) => _list<CatalogMaster>(
        s,
        _masters!,
        emptySub: s['favMastersEmptySub'],
        row: (master) => _FavoriteRow(
          key: Key('favorite-master-${master.id}'),
          removeKey: Key('favorite-remove-${master.id}'),
          title: master.name,
          subtitle: master.rating != null ? '★ ${searchRating(s, master.rating, master.reviewCount)}' : s['homeNoReviews'],
          imageUrl: master.photoUrl,
          imageCacheKey: master.photoCacheKey,
          icon: Icons.person_outline_rounded,
          onTap: () => openMaster(context, master.id),
          onRemove: () => _masters!.remove(master.id),
        ),
      );

  Widget _list<T>(Strings s, FavoriteList<T> list, {required String emptySub, required Widget Function(T item) row}) {
    if (list.loading && list.items.isEmpty && !list.failed) {
      return Center(key: const Key('favorites-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    }
    if (list.failed && (list.items.isEmpty || isDirectionClosed(list.error))) return _LoadFailed(error: list.error, onRetry: () => list.load(s.lang));
    if (list.items.isEmpty) return _CenterState(title: s['favEmpty'], titleKey: const Key('favorites-empty'), subtitle: emptySub);
    return RefreshIndicator(
      onRefresh: () => list.load(s.lang, silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          AccountCard(children: [for (final item in list.items) row(item)]),
        ],
      ),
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
  const _CenterState({this.icon, required this.title, required this.titleKey, this.subtitle, this.onRetry});
  final IconData? icon;
  final String title;
  final Key titleKey;
  final String? subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        // The empty state of 171:305687 stands right under the tabs; a failure (with its glyph) stays centred.
        return Align(
          alignment: icon == null ? Alignment.topCenter : Alignment.center,
          child: SingleChildScrollView(
            padding: icon == null ? const EdgeInsets.fromLTRB(20, 12, 20, 24) : const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, color: z.inkMuted, size: 56),
                const SizedBox(height: 12),
              ],
              Text(title, key: titleKey, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(subtitle!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
              ],
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                FilledButton(key: const Key('favorites-retry'), onPressed: onRetry, child: Text(s['retry'])),
              ],
            ]),
          ),
        );
      });
}

/// One favourite: photo, name, one line under it and «Убрать» (optimistic, with rollback in the list).
class _FavoriteRow extends StatelessWidget {
  const _FavoriteRow({super.key, required this.removeKey, required this.title, required this.subtitle, required this.imageUrl, required this.imageCacheKey, required this.icon, required this.onTap, required this.onRemove});
  final Key removeKey;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String? imageCacheKey;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final url = imageUrl;
    final placeholder = ColoredBox(color: z.surfaceAlt, child: Center(child: Icon(icon, color: z.ink, size: 20)));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
        child: LayoutBuilder(builder: (context, box) {
          final remove = TextButton(
            key: removeKey,
            style: TextButton.styleFrom(foregroundColor: z.ink, padding: const EdgeInsets.symmetric(horizontal: 8)),
            onPressed: onRemove,
            child: Text(s['favRemove'], style: ZV31Text.label, semanticsLabel: '${s['favRemove']}: $title'),
          );
          // 68: the photo, its gap and the button's padding.
          final beside = wordsFit(context, [title], ZV31Text.subtitle, box.maxWidth - 68 - lineWidth(context, s['favRemove'], ZV31Text.label));
          return Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(z.radiusThumb),
              child: SizedBox(
                width: 40,
                height: 40,
                child: url == null ? placeholder : CachedNetworkImage(imageUrl: url, cacheKey: imageCacheKey, fit: BoxFit.cover, placeholder: (_, _) => placeholder, errorWidget: (_, _, _) => placeholder),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                if (!beside) remove,
              ]),
            ),
            if (beside) remove,
          ]);
        }),
      ),
    );
  }
}
