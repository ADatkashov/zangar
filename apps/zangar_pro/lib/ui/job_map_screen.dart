import 'dart:async';

import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// The customer's address on the KUNDE Maps map (kunde_maps_sdk, PMTiles tiles;
/// ADR-010 production target). Without a customer-supplied map point it says so
/// honestly and offers directions instead.
class JobMapScreen extends StatelessWidget {
  const JobMapScreen({
    super.key,
    required this.job,
    required this.onDirections,
  });
  final Job job;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final point = job.hasMapPoint ? GeoPoint(job.latitude!, job.longitude!) : null;
    return Scaffold(
      appBar: AppBar(title: Text(s['mapTitle'])),
      body: job.hasMapPoint
          ? Column(
              children: [
                Expanded(
                  child: KundeMapView(
                    config: MapsConfig.fromEnvironment(language: s.lang),
                    initialCenter: point!,
                    initialZoom: 16,
                    dark: dark,
                    onReady: (controller) {
                      unawaited(
                        controller.markers.setAll([
                          MapMarker(
                            id: 'job',
                            point: point,
                            color: MapMarker.destination,
                          ),
                        ]),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(job.serviceTitle, style: t.titleMedium),
                        Text(
                          '${job.address} · ${formatWhen(s.lang, job.slot)}',
                          style: t.bodyMedium,
                        ),
                        const SizedBox(height: ZSpace.sm),
                        FilledButton.icon(
                          key: const Key('map-directions'),
                          onPressed: onDirections,
                          icon: const Icon(Icons.directions_outlined),
                          label: Text(s['openDirections']),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                ZStateView(
                  key: const Key('job-map-nopoint'),
                  icon: Icons.location_off_outlined,
                  title: s['mapNoPoint'],
                  message: job.address,
                  actionLabel: s['openDirections'],
                  onAction: onDirections,
                ),
              ],
            ),
    );
  }
}
