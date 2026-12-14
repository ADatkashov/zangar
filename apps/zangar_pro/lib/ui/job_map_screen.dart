import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// A road route from the specialist to the customer point.
class RouteLeg {
  const RouteLeg({required this.origin, required this.route});
  final GeoPoint origin;
  final MapRoute route;

  int get meters => route.meters.round();
  int get minutes => Eta.fromSeconds(route.seconds).minutes;
}

/// Resolves the route from the device position to [destination]; null when the
/// position or the routing service is unavailable (the route UI is then hidden,
/// never faked).
typedef RouteLoader = Future<RouteLeg?> Function(
  GeoPoint destination,
  String language,
);

/// Default loader: device GPS + the KUNDE Maps routing API.
Future<RouteLeg?> loadRouteFromDevice(
  GeoPoint destination,
  String language,
) async {
  final client = http.Client();
  try {
    final origin = await const Geolocation().currentPoint();
    if (origin == null) return null;
    final routing = Routing(
      MapsClient(MapsConfig.fromEnvironment(language: language), client),
    );
    final preview = await routing.preview(origin, destination);
    return RouteLeg(origin: origin, route: preview.route);
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Test seam: replaces the native map view.
typedef MapBuilder = Widget Function(
  BuildContext context,
  GeoPoint center,
  bool dark,
  String language,
  void Function(KundeMapController controller) onReady,
);

/// «Маршрут до клиента» (Pro ref 27): the customer point and the road route on
/// the KUNDE Maps map (ADR-010), a distance/time chip, the order card and the
/// start-route action. Without a customer point it says so honestly; without a
/// device position or routing the route chip/row are hidden.
class JobMapScreen extends StatefulWidget {
  const JobMapScreen({
    super.key,
    required this.job,
    required this.onDirections,
    this.routeLoader = loadRouteFromDevice,
    this.mapBuilder,
  });
  final Job job;
  final VoidCallback onDirections;
  final RouteLoader routeLoader;
  final MapBuilder? mapBuilder;

  @override
  State<JobMapScreen> createState() => _JobMapScreenState();
}

class _JobMapScreenState extends State<JobMapScreen> {
  KundeMapController? _controller;
  RouteLeg? _leg;
  bool _loaded = false;

  GeoPoint? get _point => widget.job.hasMapPoint
      ? GeoPoint(widget.job.latitude!, widget.job.longitude!)
      : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded && _point != null) {
      _loaded = true;
      unawaited(_loadRoute(Strings.of(context).lang));
    }
  }

  Future<void> _loadRoute(String lang) async {
    final leg = await widget.routeLoader(_point!, lang);
    if (!mounted) return;
    setState(() => _leg = leg);
    unawaited(_draw());
  }

  Future<void> _draw() async {
    final c = _controller, leg = _leg, point = _point;
    if (c == null || point == null) return;
    try {
      await c.markers.setAll([
        if (leg != null)
          MapMarker(id: 'self', point: leg.origin, color: MapMarker.self, radius: 9),
        MapMarker(id: 'job', point: point, color: MapMarker.destination),
      ]);
      if (leg != null) {
        await c.showRoutes([leg.route], leg.route);
        await c.camera.fitRoute(leg.route, top: 56, bottom: 56, left: 48, right: 72);
      }
    } catch (_) {
      // The map stays usable without the overlay.
    }
  }

  void _zoom(double delta) {
    final c = _controller;
    final center = c?.camera.center, zoom = c?.camera.zoom;
    if (c == null || center == null || zoom == null) return;
    unawaited(c.camera.moveTo(center, zoom: (zoom + delta).clamp(3, 19)));
  }

  void _recenter() {
    final c = _controller, leg = _leg, point = _point;
    if (c == null || point == null) return;
    if (leg != null) {
      unawaited(c.camera.fitRoute(leg.route, top: 56, bottom: 56, left: 48, right: 72));
    } else {
      unawaited(c.camera.moveTo(point, zoom: 16));
    }
  }

  String _km(String lang, int meters) {
    final km = (meters / 1000).toStringAsFixed(1);
    return lang == 'en' ? km : km.replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final point = _point;
    return Scaffold(
      appBar: AppBar(title: Text(s['routeTitle'])),
      body: point == null
          ? ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                ZStateView(
                  key: const Key('job-map-nopoint'),
                  icon: Icons.location_off_outlined,
                  title: s['mapNoPoint'],
                  message: widget.job.address,
                  actionLabel: s['openDirections'],
                  onAction: widget.onDirections,
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, box) {
                final mapHeight = (box.maxHeight * 0.30).clamp(190.0, 360.0);
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _mapCard(s, z, dark, point, mapHeight),
                      const SizedBox(height: ZSpace.md),
                      _orderCard(context, s, z),
                      const SizedBox(height: ZSpace.lg),
                      SizedBox(
                        height: 56,
                        child: FilledButton.icon(
                          key: const Key('route-start'),
                          style: FilledButton.styleFrom(
                            backgroundColor: z.primary,
                            foregroundColor: z.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: widget.onDirections,
                          icon: const Icon(Icons.navigation_outlined, size: 26),
                          label: Text(s['startRoute']),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _mapCard(Strings s, ZangarColors z, bool dark, GeoPoint point, double height) {
    final map = widget.mapBuilder != null
        ? widget.mapBuilder!(context, point, dark, s.lang, (c) {
            _controller = c;
            unawaited(_draw());
          })
        : KundeMapView(
            config: MapsConfig.fromEnvironment(language: s.lang),
            initialCenter: point,
            initialZoom: 15,
            dark: dark,
            onReady: (c) {
              _controller = c;
              unawaited(_draw());
            },
          );
    final leg = _leg;
    return SizedBox(
      key: const Key('route-map'),
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(child: map),
            Positioned(
              right: 12,
              top: 12,
              child: _RoundMapButton(
                key: const Key('route-recenter'),
                icon: Icons.navigation_outlined,
                onTap: _recenter,
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: _ZoomPill(onIn: () => _zoom(1), onOut: () => _zoom(-1)),
            ),
            if (leg != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: Center(
                  child: _DistanceChip(
                    key: const Key('route-distance-chip'),
                    text: '${_km(s.lang, leg.meters)} ${s['routeKm']} · ${leg.minutes} ${s['routeMin']}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _orderCard(BuildContext context, Strings s, ZangarColors z) {
    final job = widget.job;
    final t = Theme.of(context).textTheme;
    final leg = _leg;
    final kind = kindOf(job.status);
    // Active work states read green (ref 27 «В работе»); only a fresh assignment stays amber.
    final active = job.status == JobStatus.inProgress ||
        job.status == JobStatus.accepted ||
        job.status == JobStatus.enRoute ||
        job.status == JobStatus.arrived;
    final pill = active
        ? ZStatusColors(fg: z.onPrimaryContainer, bg: z.primaryContainer)
        : switch (kind) {
      ZStatusKind.pending || ZStatusKind.declined => z.pending,
      ZStatusKind.confirmed => z.confirmed,
      ZStatusKind.success => z.success,
      ZStatusKind.neutral => z.neutral,
      ZStatusKind.danger => ZStatusColors(fg: z.danger, bg: z.card),
    };
    final divider = Divider(height: 1, thickness: 1, color: z.outline.withValues(alpha: 0.6));
    final note = job.note?.trim() ?? '';
    return Material(
      key: const Key('route-order-card'),
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.orderNumber == null
                            ? job.serviceTitle
                            : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!),
                        key: const Key('route-order-title'),
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 18),
                      ),
                      if (job.orderNumber != null)
                        Text(job.serviceTitle, style: t.bodyLarge?.copyWith(color: z.ink, fontSize: 15)),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Container(
                    key: const Key('route-status'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: pill.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusLabel(s, job.status),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.labelMedium?.copyWith(color: pill.fg, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            divider,
            _InfoRow(
              icon: Icons.location_on_outlined,
              title: s['clientAddress'],
              body: job.address,
              bodyKey: const Key('route-address'),
            ),
            if (leg != null) ...[
              divider,
              _InfoRow(
                key: const Key('route-row'),
                icon: Icons.directions_car_outlined,
                title: s['routeLabel'],
                body: '${_km(s.lang, leg.meters)} ${s['routeKm']} · ≈ ${leg.minutes} ${s['routeMin']}',
                trailing: _OpenInMaps(
                  key: const Key('route-open-external'),
                  label: s['openInMaps'],
                  onTap: widget.onDirections,
                ),
              ),
            ],
            if (note.isNotEmpty) ...[
              divider,
              _InfoRow(
                key: const Key('route-comment'),
                icon: Icons.description_outlined,
                title: s['note'],
                body: note,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.bodyKey,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String body;
  final Key? bodyKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 26, color: z.ink),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(body, key: bodyKey, style: t.bodyLarge?.copyWith(color: z.ink, fontSize: 15)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: ZSpace.sm), trailing!],
        ],
      ),
    );
  }
}

class _OpenInMaps extends StatelessWidget {
  const _OpenInMaps({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.primaryContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget, maxWidth: 190),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.map_outlined, size: 22, color: z.onPrimaryContainer),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: z.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DistanceChip extends StatelessWidget {
  const _DistanceChip({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.directions_car, size: 24, color: z.ink),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: z.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundMapButton extends StatelessWidget {
  const _RoundMapButton({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 26, color: z.ink),
        ),
      ),
    );
  }
}

class _ZoomPill extends StatelessWidget {
  const _ZoomPill({required this.onIn, required this.onOut});
  final VoidCallback onIn;
  final VoidCallback onOut;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 3,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: const Key('route-zoom-in'),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            onTap: onIn,
            child: SizedBox(width: 48, height: 48, child: Icon(Icons.add, size: 28, color: z.ink)),
          ),
          Divider(height: 1, indent: 10, endIndent: 10, color: z.outline),
          InkWell(
            key: const Key('route-zoom-out'),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
            onTap: onOut,
            child: SizedBox(width: 48, height: 48, child: Icon(Icons.remove, size: 28, color: z.ink)),
          ),
        ],
      ),
    );
  }
}
