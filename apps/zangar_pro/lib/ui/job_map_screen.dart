import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// The customer's address on a map (OSM tiles, same integration as Client checkout).
/// Without a customer-supplied map point it says so honestly and offers directions instead.
class JobMapScreen extends StatelessWidget {
  const JobMapScreen({
    super.key,
    required this.job,
    required this.onDirections,
  });
  final Job job;
  final VoidCallback onDirections;

  static const _invert = ColorFilter.matrix(<double>[
    -0.8, 0, 0, 0, 255, //
    0, 0, -0.8, 0, 255,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(s['mapTitle'])),
      body: job.hasMapPoint
          ? Column(
              children: [
                Expanded(
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(job.latitude!, job.longitude!),
                      initialZoom: 16,
                      minZoom: 9,
                      maxZoom: 19,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      Builder(
                        builder: (context) {
                          final layer = TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'kz.zangar.zangar_pro',
                            maxNativeZoom: 19,
                          );
                          return dark
                              ? ColorFiltered(
                                  colorFilter: _invert,
                                  child: layer,
                                )
                              : layer;
                        },
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(job.latitude!, job.longitude!),
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.location_on,
                              size: 44,
                              color: z.primary,
                            ),
                          ),
                        ],
                      ),
                      SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
                    ],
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
