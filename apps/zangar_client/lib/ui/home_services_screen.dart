import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'async_view.dart';
import 'components.dart';
import 'service_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Home Services as a separate service inside ZANGAR. Data comes from the catalog contract only; when it is not connected the screen says so.
class HomeServicesScreen extends StatefulWidget {
  const HomeServicesScreen({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<HomeServicesScreen> createState() => _HomeServicesScreenState();
}

class _HomeServicesScreenState extends State<HomeServicesScreen> {
  late final TextEditingController _c = TextEditingController(text: widget.initialQuery);
  late String _q = widget.initialQuery.trim().toLowerCase();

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
          const SizedBox(height: ZSpace.lg),
          Text(s['services'], style: t.headlineSmall),
          const SizedBox(height: ZSpace.sm),
          AsyncList<ServiceOffer>(
            load: scope.catalog.listServices,
            emptyTitle: s['emptyServicesTitle'],
            emptyBody: s['emptyServicesBody'],
            builder: (context, all) {
              final list = _q.isEmpty ? all : all.where((e) => e.title.toLowerCase().contains(_q) || e.summary.toLowerCase().contains(_q)).toList();
              return Column(children: [
                for (final o in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ServiceRow(offer: o, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ServiceScreen(offer: o)))),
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
