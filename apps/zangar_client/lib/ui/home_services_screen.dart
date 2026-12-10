import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../service_details/service_details_screen.dart';
import '../shell/scope.dart';
import 'async_view.dart';
import 'components.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Home Services as a separate service inside ZANGAR. Data comes from the catalog contract only; when it is not connected the screen says so.
class HomeServicesScreen extends StatefulWidget {
  const HomeServicesScreen({super.key, this.initialQuery = '', this.initialCategory, this.loadServices});
  final String initialQuery;

  /// Category id preselected when the screen is opened from a Home tile or banner.
  final String? initialCategory;
  final Future<List<ServiceOffer>> Function(String? category)? loadServices;

  @override
  State<HomeServicesScreen> createState() => _HomeServicesScreenState();
}

class _HomeServicesScreenState extends State<HomeServicesScreen> {
  late final TextEditingController _c = TextEditingController(text: widget.initialQuery);
  late String _q = widget.initialQuery.trim().toLowerCase();
  late String? _category = widget.initialCategory;
  List<OfferCategory> _categories = const [];
  bool _categoriesAsked = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final scope = BookingScope.of(context);
    final loadServices = widget.loadServices;
    final category = _category;
    if (!_categoriesAsked) {
      _categoriesAsked = true;
      // The chips are an optional refinement: a failure leaves the plain list.
      scope.catalog.listCategories().then((c) {
        if (mounted) setState(() => _categories = c);
      }).catchError((_) {});
    }
    return Scaffold(
      appBar: AppBar(title: Text(s['homeServices'])),
      body: ListView(
        key: const Key('home-services'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
        children: [
          TextField(
            key: const Key('search'),
            controller: _c,
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            decoration: InputDecoration(hintText: s['search'], prefixIcon: const Icon(Icons.search)),
          ),
          if (_categories.isNotEmpty || _category != null) ...[
            const SizedBox(height: ZSpace.sm),
            SizedBox(
              height: 44,
              child: ListView(
                key: const Key('category-chips'),
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(key: const Key('category-all'), label: Text(s['categoryAll']), selected: _category == null, onSelected: (_) => setState(() => _category = null)),
                  ),
                  for (final c in _categories)
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(key: Key('category-${c.id}'), label: Text(c.title(s.lang)), selected: _category == c.id, onSelected: (_) => setState(() => _category = c.id)),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: ZSpace.lg),
          Text(s['services'], style: t.headlineSmall),
          const SizedBox(height: ZSpace.sm),
          AsyncList<ServiceOffer>(
            key: loadServices == null ? null : ValueKey(category),
            load: loadServices == null ? scope.catalog.listServices : () => loadServices(category),
            emptyTitle: s['emptyServicesTitle'],
            emptyBody: s['emptyServicesBody'],
            builder: (context, all) {
              final list = [
                for (final e in all)
                  if ((_category == null || e.categoryId == _category) && (_q.isEmpty || e.title.toLowerCase().contains(_q) || e.summary.toLowerCase().contains(_q))) e,
              ];
              return Column(children: [
                for (final o in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ServiceRow(offer: o, onTap: () => openServiceDetails(context, o.id, city: ShellScope.of(context).home.data?.city.slug)),
                  ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.offer, required this.onTap});
  final ServiceOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: ZCard(
        key: Key('service-${offer.id}'),
        onTap: onTap,
        child: Row(children: [
          MasterAvatar(name: offer.masterName, photoUrl: offer.photoUrl),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(offer.title, style: t.titleMedium),
              Text(offer.summary, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
              const SizedBox(height: 4),
              Text('${s['priceFrom']} ${formatPrice(offer.priceFromTenge)}', style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).primary, fontWeight: FontWeight.w700)),
            ]),
          ),
          Icon(Icons.chevron_right, color: ZangarColors.of(context).muted),
        ]),
      ),
    );
  }
}
