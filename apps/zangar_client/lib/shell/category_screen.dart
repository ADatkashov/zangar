import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_repository.dart';
import '../home/home_controller.dart';
import '../marketing/growth_api.dart';
import '../ui/strings.dart';
import 'catalog_results.dart';

/// One category's services (V3.1 `670:657452`): opened from a Home or hub tile, Back returns there.
/// Search and the other categories stay in the full catalog.
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.category, required this.repository, required this.city, required this.home, required this.onOpenService});

  final String category;
  final CatalogRepository? repository;
  final String? city;
  final HomeController? home;
  final void Function(String id, String? city) onOpenService;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late final _catalog = CatalogController(widget.repository);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _catalog.apply(category: widget.category);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 220) _catalog.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final growth = signedInGrowthOf(context);
      if (growth == null) return;
      reportMarketingEvent(growth, 'category_viewed', dedupeKey: 'cv:${widget.category}:${marketingDay()}', props: {'category': widget.category});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Strings.of(context).lang;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _catalog.configure(language: language, city: widget.city);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _catalog.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) {
          final s = Strings.of(context);
          return Scaffold(
            backgroundColor: ZV31.of(context).bg,
            body: ListenableBuilder(
              listenable: _catalog,
              builder: (context, _) => Column(children: [
                AccountHeader(title: _catalog.filters.where((f) => f.id == _catalog.category).firstOrNull?.title ?? s['verticalHome'], backLabel: s['back']),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _catalog.refresh,
                    child: CustomScrollView(
                      key: const Key('category-screen'),
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          sliver: CatalogResults(
                            catalog: _catalog,
                            home: widget.home,
                            onSelectCategory: _catalog.select,
                            onOpenService: (id) => widget.onOpenService(id, _catalog.resolvedCity),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          );
        },
      );
}
