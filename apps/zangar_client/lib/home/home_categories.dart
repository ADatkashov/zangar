import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../booking/scope.dart';
import '../catalog/catalog_repository.dart';
import '../shell/quick_category_chips.dart';
import '../ui/strings.dart';
import 'home_cards.dart' show homePhoto;
import 'home_models.dart';

/// The category circles of Home. The Home answer has no category picture; the catalog's category list has one, so
/// it is read here and matched by id. Without it (none stored, no network) a circle shows the category glyph.
class HomeCategories extends StatefulWidget {
  const HomeCategories({super.key, required this.categories, required this.city, required this.refresh, required this.onOpen, required this.onAll});

  final List<HomeCategory> categories;
  final String city;

  /// Changes whenever Home was reloaded, so the short-lived picture links are read again with it.
  final Object refresh;
  final ValueChanged<String> onOpen;
  final VoidCallback onAll;

  /// The frame's grid is two rows of four, the last circle being "All".
  static const shown = 7;

  @override
  State<HomeCategories> createState() => _HomeCategoriesState();
}

class _HomeCategoriesState extends State<HomeCategories> {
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
  void didUpdateWidget(HomeCategories oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh) unawaited(_load());
  }

  Future<void> _load() async {
    final seq = ++_seq;
    final api = BookingScope.of(context).api;
    if (api is! CatalogRepository) return;
    try {
      final page = await (api as CatalogRepository).categoryPage(language: _lang!, city: widget.city, query: '', page: 0);
      if (!mounted || seq != _seq) return;
      setState(() => _photos = {for (final c in page.items) c.id: ?c.imageUrl});
    } on Object {
      // The glyphs stay; the catalog screen is where a failure is reported.
    }
  }

  @override
  Widget build(BuildContext context) => QuickCategoryChips(
        categories: widget.categories.take(HomeCategories.shown).toList(),
        photoOf: (id) => homePhoto(_photos[id], logicalWidth: 96),
        onOpen: widget.onOpen,
        allLabel: Strings.of(context)['homeAll'],
        onAll: widget.onAll,
      );
}
