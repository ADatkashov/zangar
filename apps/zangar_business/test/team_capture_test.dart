import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';

import 'support/shot.dart';
import 'order_fixtures.dart' show FakeApi;

FakeApi referenceTeam() {
  const people = [
    ('Ерлан Ахметов', 'Сантехник', 28, 4.9),
    ('Айдар Нурланов', 'Электрик', 24, 4.8),
    ('Динара Касымова', 'Клининг', 18, 4.8),
  ];
  final api = FakeApi([], team: [
    for (final (index, p) in people.indexed)
      Specialist(id: 's$index', name: p.$1, specialtyRu: p.$2, linked: true, active: true),
  ]);
  for (final (index, p) in people.indexed) {
    api.statsById['s$index'] = SpecialistStats(
      specialistId: 's$index', completedOrders: p.$3, activeOrders: 1,
      publishedReviews: 10, ratingAvg: p.$4,
    );
  }
  return api;
}

void main() {
  testWidgets('team statistics reference 52', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref52', TeamStatsScreen(api: referenceTeam()),
        logical: const Size(400, 800));
  });
}
