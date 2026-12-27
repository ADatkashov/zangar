import 'package:material_ui/material_ui.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../jobs/models.dart';

/// External navigator for the job's point. Without coordinates the sheet only copies the address: it is
/// never sent to a map provider.
Future<void> openJobMap(BuildContext context, Job job, [MapAction action = MapAction.route]) => openInMaps(
  context,
  action: action,
  destination: MapDestination.tryParse(job.latitude, job.longitude),
  address: job.address,
);

/// Whether an external map action has anything to offer for [job].
bool hasDestination(Job job) =>
    MapDestination.tryParse(job.latitude, job.longitude) != null || job.address.trim().isNotEmpty;

/// «Открыть на карте» (and «Построить маршрут» unless the screen already has a route control).
class JobMapButtons extends StatelessWidget {
  const JobMapButtons({super.key, required this.job, this.showRoute = true});
  final Job job;
  final bool showRoute;

  @override
  Widget build(BuildContext context) => MapActionButtons(
    latitude: job.latitude,
    longitude: job.longitude,
    address: job.address,
    showRoute: showRoute,
  );
}
