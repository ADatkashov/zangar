import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import 'components.dart';
import 'schedule_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

class ServiceScreen extends StatelessWidget {
  const ServiceScreen({super.key, required this.offer});
  final ServiceOffer offer;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
        children: [
          if (offer.photoUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(ZSpace.radius),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.network(offer.photoUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: ZangarColors.of(context).skeleton)),
              ),
            ),
          const SizedBox(height: ZSpace.md),
          Text(offer.title, key: const Key('service-title'), style: t.headlineMedium),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            MasterAvatar(name: offer.masterName, photoUrl: offer.photoUrl, size: 36),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(offer.masterName, style: t.titleMedium)),
          ]),
          if (offer.rating != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.xs),
              child: Text('★ ${offer.rating!.toStringAsFixed(1)}${offer.reviews == null ? '' : ' · ${offer.reviews} ${s['reviews']}'}'),
            ),
          const SizedBox(height: ZSpace.md),
          Text(offer.summary, style: t.bodyLarge),
          if (offer.included.isNotEmpty) ...[
            const SizedBox(height: ZSpace.lg),
            Text(s['included'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            for (final i in offer.included)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.check, size: 20, color: ZangarColors.of(context).primary),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: Text(i)),
                ]),
              ),
          ],
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Row(children: [
              Expanded(child: Text('${s['priceFrom']} ${formatPrice(offer.priceFromTenge)}', style: t.titleLarge?.copyWith(color: ZangarColors.of(context).primary))),
            ]),
          ),
          if (offer.hours != null) ...[
            const SizedBox(height: ZSpace.sm),
            Text('${s['hours']}: ${offer.hours}', style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: FilledButton(
            key: const Key('pick-date'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScheduleScreen(offer: offer))),
            child: Text(s['pickDateTime']),
          ),
        ),
      ),
    );
  }
}
