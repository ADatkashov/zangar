import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'async_view.dart';
import 'components.dart';
import 'service_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Services in Almaty. Data comes from the catalog contract only; when it is not connected the screen says so.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final scope = BookingScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
      children: [
        Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.home_repair_service, color: ZangarColors.of(context).primary),
            const SizedBox(width: ZSpace.sm),
            Text('ZANGAR', style: t.titleLarge, textScaler: TextScaler.noScaling),
          ]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: ZangarColors.of(context).card, borderRadius: BorderRadius.circular(999), border: Border.all(color: ZangarColors.of(context).outline)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_on_outlined, size: 18, color: ZangarColors.of(context).primary),
              const SizedBox(width: 4),
              Text(s['city'], style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('search'),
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
