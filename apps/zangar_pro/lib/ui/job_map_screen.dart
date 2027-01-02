import 'dart:async';

import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_map_controls.dart';
import 'job_maps.dart';
import 'pro_comms_page.dart';
import 'pro_v31.dart';
import 'strings.dart';
import 'job_route_bar.dart';
import 'job_route_loader.dart';

export 'job_route_loader.dart' show RouteLeg, RouteLoader, loadRouteFromDevice;

/// Test seam: replaces the native map view.
typedef MapBuilder = Widget Function(
  BuildContext context,
  GeoPoint center,
  bool dark,
  String language,
  void Function(KundeMapController controller) onReady,
);

/// «Маршрут» (frame 127:202836): the map screen first, an external navigator from its button.
Future<void> openRouteScreen(BuildContext context, Job job) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => JobMapScreen(job: job, onDirections: () => openJobMap(context, job))),
);

/// V3.1 «Маршрут» (`127:202836`): the customer point and the road route on the KUNDE Maps map (ADR-010), then whose
/// order it is, the address and the button to the navigator. Without a customer point it says so; without a device
/// position or routing there is no route line and no distance. Not in the frame: the map controls (zoom must not need a
/// pinch), the distance, copying the address, the customer's note and «Открыть на карте».
class JobMapScreen extends StatefulWidget {
  const JobMapScreen({
    super.key,
    required this.job,
    required this.onDirections,
    this.onCall,
    this.routeLoader = loadRouteFromDevice,
    this.mapBuilder,
  });
  final Job job;
  final VoidCallback onDirections;

  /// Passed by the job screen; the V3.1 frame draws no call here (it is on the job and on the client screen).
  final VoidCallback? onCall;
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
    final leg = await loadRouteSafely(widget.routeLoader, _point!, lang);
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
  Widget build(BuildContext context) => ProV31(child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    final s = Strings.of(context);
    final point = _point;
    return ProCommsPage(
      title: s['mapAddressTitle'],
      bottom: point == null ? null : BuildRouteBar(onPressed: widget.onDirections),
      body: point == null
          ? ListView(
              children: [
                ZV31State.empty(
                  key: const Key('job-map-nopoint'),
                  glyph: ZV31Glyph.mapPin,
                  title: s['mapNoPoint'],
                  body: widget.job.address,
                  action: s['openDirections'],
                  onAction: widget.onDirections,
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  Expanded(child: _map(context, s, point)),
                  // At large text the details scroll and the map keeps its share.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * 0.6),
                    child: SingleChildScrollView(child: _details(context, s)),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _map(BuildContext context, Strings s, GeoPoint point) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    void ready(KundeMapController c) {
      _controller = c;
      unawaited(_draw());
    }

    final map =
        widget.mapBuilder?.call(context, point, dark, s.lang, ready) ??
        KundeMapView(
          config: MapsConfig.fromEnvironment(language: s.lang),
          initialCenter: point,
          initialZoom: 15,
          dark: dark,
          onReady: ready,
        );
    final leg = _leg;
    return Stack(
      key: const Key('route-map'),
      children: [
        Positioned.fill(child: map),
        Positioned(
          right: 12,
          top: 12,
          child: RoundMapButton(key: const Key('route-recenter'), icon: Icons.navigation_outlined, onTap: _recenter),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: MapZoomPill(onIn: () => _zoom(1), onOut: () => _zoom(-1)),
        ),
        if (leg != null)
          Positioned(
            left: 12,
            right: 72,
            bottom: 12,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: _DistanceChip(
                key: const Key('route-distance-chip'),
                text: '${_km(s.lang, leg.meters)} ${s['routeKm']} · ${leg.minutes} ${s['routeMin']}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _details(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final job = widget.job;
    final note = job.note?.trim() ?? '';
    final order = job.orderNumber == null ? job.serviceTitle : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [?job.customerName, order].join(' · '),
            key: const Key('route-order-title'),
            style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
          ),
          Row(
            children: [
              Expanded(
                child: Text(job.address, key: const Key('route-address'), style: ZV31Text.section.copyWith(color: z.ink)),
              ),
              IconButton(
                key: const Key('route-copy-address'),
                tooltip: s['copyAddress'],
                onPressed: () => ZClipboard.copy(context, job.address, message: s['addressCopied']),
                icon: Icon(Icons.content_copy_outlined, size: 20, color: z.inkMuted),
              ),
            ],
          ),
          Text(s['mapClientPoint'], style: muted),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(note, key: const Key('route-comment'), style: ZV31Text.body.copyWith(color: z.ink)),
          ],
          const SizedBox(height: 8),
          // The route button is pinned below; this opens the same point outside ZANGAR.
          JobMapButtons(job: job, showRoute: false),
        ],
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
