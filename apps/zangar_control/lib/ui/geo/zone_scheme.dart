import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../geo/geo_api.dart';

/// `#RRGGBB` -> colour, or null when malformed.
Color? parseZoneColor(String hex) {
  final m = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(hex.trim());
  return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// Parses "lat, lon" lines. Returns null when any line is malformed or a coordinate is out of range.
List<GeoVertex>? parsePolygonText(String text) {
  final out = <GeoVertex>[];
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final parts = line.split(RegExp(r'[,;\s]+')).where((p) => p.isNotEmpty).toList();
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0]);
    final lon = double.tryParse(parts[1]);
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite) return null;
    if (lat.abs() > 90 || lon.abs() > 180) return null;
    out.add(GeoVertex(lat, lon));
  }
  return out;
}

String polygonToText(List<GeoVertex> polygon) => polygon.map((v) => '${v.lat}, ${v.lon}').join('\n');

typedef SchemeZone = ({List<GeoVertex> polygon, Color color, bool active, bool selected});

class _SchemePainter extends CustomPainter {
  _SchemePainter(this.zones, this.grid, this.outline);
  final List<SchemeZone> zones;
  final Color grid;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final points = [for (final z in zones) ...z.polygon];
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..color = grid;
    canvas.drawRect(Offset.zero & size, frame);
    if (points.isEmpty) return;
    var minLat = points.first.lat, maxLat = minLat, minLon = points.first.lon, maxLon = minLon;
    for (final p in points) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lon < minLon) minLon = p.lon;
      if (p.lon > maxLon) maxLon = p.lon;
    }
    final spanLat = (maxLat - minLat).abs() < 1e-9 ? 1e-6 : maxLat - minLat;
    final spanLon = (maxLon - minLon).abs() < 1e-9 ? 1e-6 : maxLon - minLon;
    const pad = 12.0;
    final scale = math.min((size.width - pad * 2) / spanLon, (size.height - pad * 2) / spanLat);
    final dx = (size.width - spanLon * scale) / 2;
    final dy = (size.height - spanLat * scale) / 2;
    Offset at(GeoVertex v) => Offset(dx + (v.lon - minLon) * scale, dy + (maxLat - v.lat) * scale);
    for (final z in zones) {
      if (z.polygon.length < 3) continue;
      final path = Path()..addPolygon([for (final v in z.polygon) at(v)], true);
      canvas.drawPath(path, Paint()..color = z.color.withValues(alpha: z.active ? (z.selected ? 0.45 : 0.28) : 0.10));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = z.selected ? 3 : 1.5
          ..color = z.active ? z.color : outline,
      );
    }
  }

  @override
  bool shouldRepaint(_SchemePainter old) => old.zones != zones || old.grid != grid || old.outline != outline;
}

/// A schematic (no base map) drawing of zone outlines fitted into one box.
class ZoneScheme extends StatelessWidget {
  const ZoneScheme({super.key, required this.zones, required this.label});
  final List<SchemeZone> zones;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      label: label,
      image: true,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ZSpace.radius),
          child: ColoredBox(
            color: z.muted.withValues(alpha: 0.06),
            child: CustomPaint(painter: _SchemePainter(zones, z.muted.withValues(alpha: 0.4), z.muted)),
          ),
        ),
      ),
    );
  }
}
