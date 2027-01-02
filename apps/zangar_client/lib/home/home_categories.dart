import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../booking/scope.dart';
import '../catalog/catalog_repository.dart';
import '../shell/quick_category_chips.dart';
import '../ui/strings.dart';
import 'home_cards.dart' show homePhoto;
import 'home_models.dart';

/// The Home answer has no category picture; the catalog's category list has one, so it is read here and matched by
/// id. Without it (none stored, no network) the caller shows the category glyph.
class CategoryPhotos extends StatefulWidget {
  const CategoryPhotos({super.key, required this.city, required this.refresh, required this.builder});

  final String? city;

  /// Changes whenever Home was reloaded, so the short-lived picture links are read again with it.
  final Object refresh;
  final Widget Function(BuildContext context, String? Function(String id) urlOf) builder;

  @override
  State<CategoryPhotos> createState() => _CategoryPhotosState();
}

class _CategoryPhotosState extends State<CategoryPhotos> {
  Map<String, String> _photos = const {};
  String? _lang;
  int _seq = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang != _lang) {
      _lang = lang;
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(CategoryPhotos oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh || oldWidget.city != widget.city) unawaited(_load());
  }

  Future<void> _load() async {
    final seq = ++_seq;
    final api = BookingScope.of(context).api;
    if (api is! CatalogRepository) return;
    try {
      final photos = <String, String>{};
      for (var n = 0; n < 5; n++) {
        final page = await (api as CatalogRepository).categoryPage(language: _lang!, city: widget.city, query: '', page: n);
        if (!mounted || seq != _seq) return;
        photos.addAll({for (final c in page.items) c.id: ?c.imageUrl});
        if (!page.hasMore) break;
      }
      setState(() => _photos = photos);
    } on Object {
      // The glyphs stay; the catalog screen is where a failure is reported.
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, (id) => _photos[id]);
}

/// The category circles of Home.
class HomeCategories extends StatelessWidget {
  const HomeCategories({super.key, required this.categories, required this.city, required this.refresh, required this.onOpen, required this.onAll});

  final List<HomeCategory> categories;
  final String city;
  final Object refresh;
  final ValueChanged<String> onOpen;
  final VoidCallback onAll;

  /// The frame's grid is two rows of four, the last circle being "All".
  static const shown = 7;

  @override
  Widget build(BuildContext context) => CategoryPhotos(
        city: city,
        refresh: refresh,
        builder: (context, urlOf) => QuickCategoryChips(
          categories: categories.take(shown).toList(),
          photoOf: (id) => homePhoto(urlOf(id), logicalWidth: 96),
          onOpen: onOpen,
          allLabel: Strings.of(context)['homeAll'],
          onAll: onAll,
        ),
      );
}
