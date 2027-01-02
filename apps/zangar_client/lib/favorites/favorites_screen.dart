import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../verticals/direction_closed.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../shell/scope.dart' show ShellScope;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../verticals/vertical_module.dart';
import 'favorites_tabs.dart';
import 'favorites_api.dart';
import 'favorites_controller.dart';

/// Favourites (V3.1 127:104328): the signed-in user's services, newest first, and each direction's own tab. The frame
/// also shows a «Мастера» tab; there is no such data in the contract, so it is not faked.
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
    final ctl = _ctl!;
    final registry = VerticalScope.of(context);
    return AccountTheme(
      builder: (_) => Scaffold(
        key: const Key('favorites-screen'),
        body: Column(children: [
          AccountHeader(title: s['favTitle'], backLabel: s['detailsBack']),
          if (!registry.isEmpty)
            FavoritesTabs(registry: registry, homeLabel: s['favServicesTab'], selected: _vertical, onSelected: (code) => setState(() => _vertical = code)),
          Expanded(child: registry.byCode(_vertical ?? '')?.favorites(context) ?? _services(s, ctl)),
        ]),
      ),
    );
  }

  Widget _services(Strings s, FavoritesController ctl) {
    if (ctl.loading && ctl.items.isEmpty && !ctl.failed) {
      return Center(key: const Key('favorites-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    }
    if (ctl.failed && (ctl.items.isEmpty || isDirectionClosed(ctl.error))) return _LoadFailed(error: ctl.error, onRetry: () => ctl.load(s.lang));
    if (ctl.items.isEmpty) return _CenterState(title: s['favEmpty'], titleKey: const Key('favorites-empty'), subtitle: s['favEmptySub']);
    return RefreshIndicator(
      onRefresh: () => ctl.load(s.lang, silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          AccountCard(children: [
            for (final item in ctl.items)
              _FavoriteRow(key: Key('favorite-${item.id}'), item: item, onTap: () => openServiceDetails(context, item.id, city: ShellScope.of(context).home.citySlug), onRemove: () => ctl.remove(item.id)),
          ]),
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

/// One favourite service: photo, title, published price and «Убрать» (optimistic, with rollback in the controller).
class _FavoriteRow extends StatelessWidget {
  const _FavoriteRow({super.key, required this.item, required this.onTap, required this.onRemove});
  final CatalogService item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final url = item.imageUrl;
    final placeholder = ColoredBox(color: z.surfaceAlt, child: Center(child: Icon(Icons.home_repair_service_outlined, color: z.ink, size: 20)));
    final price = switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
        child: LayoutBuilder(builder: (context, box) {
          final remove = TextButton(
            key: Key('favorite-remove-${item.id}'),
            style: TextButton.styleFrom(foregroundColor: z.ink, padding: const EdgeInsets.symmetric(horizontal: 8)),
            onPressed: onRemove,
            child: Text(s['favRemove'], style: ZV31Text.label, semanticsLabel: '${s['favRemove']}: ${item.title}'),
          );
          // 68: the photo, its gap and the button's padding.
          final beside = wordsFit(context, [item.title], ZV31Text.subtitle, box.maxWidth - 68 - lineWidth(context, s['favRemove'], ZV31Text.label));
          return Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(z.radiusThumb),
              child: SizedBox(
                width: 40,
                height: 40,
                child: url == null ? placeholder : CachedNetworkImage(imageUrl: url, cacheKey: item.imageCacheKey, fit: BoxFit.cover, placeholder: (_, _) => placeholder, errorWidget: (_, _, _) => placeholder),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                Text(price, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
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
