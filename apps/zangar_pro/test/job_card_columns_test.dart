import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_card.dart';

import 'support/fake_jobs.dart';

/// The order card stacked into one column on a 411 dp phone (DEV run 51638386686); ref 16 has two.
void main() {
  for (final (width, scale, twoColumns) in [
    (411.0, 1.0, true),
    (320.0, 1.0, false),
    (411.0, 2.0, false),
  ]) {
    testWidgets('order card columns at $width dp x$scale', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: proLightTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProJobCard(
                job: job(JobStatus.inProgress),
                statusLabel: 'В работе',
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final address = t.getTopLeft(find.byIcon(Icons.location_on_outlined));
      final date = t.getTopLeft(find.byIcon(Icons.calendar_today_outlined));
      expect(date.dx > address.dx, twoColumns);
      expect(t.takeException(), isNull);
    });
  }
}
