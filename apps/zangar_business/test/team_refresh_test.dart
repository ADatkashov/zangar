import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/team_screen.dart';

import 'business_screens_test.dart' show pumpScreen;
import 'order_fixtures.dart' show FakeApi, erlan;

class _DelayedStats extends FakeApi {
  _DelayedStats(List<Specialist> people) : super([], team: people);

  final requests = <Completer<SpecialistStats>>[];

  @override
  Future<SpecialistStats> specialistStats(String specialistId) {
    final request = Completer<SpecialistStats>();
    requests.add(request);
    return request.future;
  }
}

Future<void> _refresh(WidgetTester t) async {
  await t.tap(find.byKey(const Key('team-menu')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('refresh-team')));
  await t.pumpAndSettle();
}

void main() {
  const person = Specialist(
    id: 'sp1',
    name: 'A',
    active: true,
    linked: true,
    available: false,
    specialtyRu: 'Маляр',
    specialtyEn: 'Painter',
    specialtyKk: 'Сырлаушы',
  );
  for (final (lang, query, label) in [
    ('ru', 'МАЛЯР', 'Не на смене'),
    ('kk', 'СЫРЛАУШЫ', 'Ауысымда емес'),
    ('en', 'PAINTER', 'Off shift'),
  ]) {
    testWidgets('search matches the displayed specialty in $lang', (t) async {
      await pumpScreen(t, TeamScreen(api: FakeApi([], team: const [person])), lang: lang);
      final search = find.byKey(const Key('team-search'));
      await t.enterText(search, 'xyz');
      await t.pump();
      expect(find.byKey(const Key('team-no-match')), findsOneWidget);
      await t.enterText(search, ' $query ');
      await t.pump();
      expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    });
  }

  const rating = SpecialistStats(specialistId: 'sp1', completedOrders: 2, activeOrders: 0, publishedReviews: 2, ratingAvg: 4);
  testWidgets('late and failed refreshes cannot restore old ratings', (t) async {
    final api = _DelayedStats([erlan]);
    await pumpScreen(t, TeamScreen(api: api));
    final badge = find.byKey(const Key('specialist-rating-sp1'));
    await _refresh(t);
    api.requests.first.complete(rating);
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    api.requests[1].complete(rating);
    await t.pumpAndSettle();
    expect(badge, findsOneWidget);
    await _refresh(t);
    api.requests.last.completeError(StateError('offline'));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
  });

  testWidgets('refresh shares the request limit and abandons queued stale work', (t) async {
    final api = _DelayedStats([
      for (var i = 0; i < 6; i++) Specialist(id: '$i', name: 'A', active: true, linked: true),
    ]);
    await pumpScreen(t, TeamScreen(api: api));
    expect(api.requests, hasLength(4));
    await _refresh(t);
    expect(api.requests, hasLength(4));
    for (var i = 0; i < 10; i++) {
      api.requests[i].completeError(StateError('offline'));
      await t.pumpAndSettle();
    }
    expect(api.requests, hasLength(10));
  });
}
