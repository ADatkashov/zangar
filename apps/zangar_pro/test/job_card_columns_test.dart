import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_card.dart';

import 'support/fake_jobs.dart';

/// The V3.1 order card is one column at every width; it must not overflow and keeps the facts in order.
void main() {
  for (final (width, scale) in [(411.0, 1.0), (320.0, 1.0), (411.0, 2.0)]) {
    testWidgets('order card at $width dp x$scale', (t) async {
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
      final title = t.getTopLeft(find.text('Электрик'));
      final address = t.getTopLeft(find.textContaining('Абая 10, 25'));
      expect(address.dy, greaterThan(title.dy));
      expect(address.dx, title.dx);
      expect(find.text('В работе'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
