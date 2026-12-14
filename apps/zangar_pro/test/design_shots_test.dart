import 'package:flutter_test/flutter_test.dart';
import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';

import 'support/shot.dart';

/// Neutral stand-in for the native map (the real MapLibre view cannot render
/// in a headless test). Used only by design captures.
class _FakeMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF1EFE8));
    final road = Paint()..color = Colors.white..strokeWidth = 5;
    for (var x = 0.0; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x + 20, size.height), road);
    }
    for (var y = 0.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 12), road);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

void main() {
  final job = Job(
    id: 'j',
    status: JobStatus.inProgress,
    serviceTitle: 'Ремонт смесителя',
    slot: DateTime(2026, 12, 15, 10),
    street: 'ул. Абая, 102',
    apartment: 'кв. 34',
    note: 'Протекает смеситель на кухне, нужен ремонт или замена.',
    version: 1,
    latitude: 43.24,
    longitude: 76.89,
    orderNumber: '12458',
  );
  testWidgets('capture pro ref 27 route', skip: !shotsEnabled, (t) async {
    final route = MapRoute({
      'distance_m': 4700,
      'duration_s': 900,
      'steps': <Object>[],
      'geometry': {
        'coordinates': [
          [76.88, 43.23],
          [76.89, 43.24],
        ],
      },
    });
    await captureScreen(
      t,
      'pro27',
      JobMapScreen(
        job: job,
        onDirections: () {},
        routeLoader: (d, l) async =>
            RouteLeg(origin: const GeoPoint(43.23, 76.88), route: route),
        mapBuilder: (c, center, dark, lang, ready) =>
            CustomPaint(painter: _FakeMapPainter()),
      ),
    );
  });
}
