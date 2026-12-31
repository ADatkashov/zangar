import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/location/location_sharing.dart';
import 'package:zangar_pro/ui/location_sharing_card.dart';
import 'package:zangar_pro/ui/location_sharing_scope.dart';

import 'support/fake_jobs.dart' show job;
import 'support/fake_sharing.dart';

void main() {
  testWidgets('the last send time is city time, not the phone zone', (t) async {
    CityTime.reset();
    final trip = job(JobStatus.enRoute);
    final sharing = LocationSharing(
      api: FakeLocationApi(),
      source: FakePositions(),
      jobs: () async => [trip],
      now: () => DateTime.utc(2026, 12, 31, 6, 5),
    );
    addTearDown(sharing.dispose);
    await t.pumpWidget(MaterialApp(home: LocationSharingScope(sharing: sharing, child: Scaffold(body: LocationSharingCard(job: trip)))));
    await sharing.start(trip);
    await t.pump();
    expect(find.textContaining('11:05'), findsOneWidget);
    await sharing.stop();
  });
}
