import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_details_card.dart';

/// The order number on job details was cut on a 411 dp device (DEV frame 2026-12-24).
void main() {
  for (final (width, scale) in [(320.0, 1.0), (411.0, 1.0), (320.0, 2.0)]) {
    testWidgets('job details keeps the whole order number at $width dp x$scale', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final job = Job(
        id: 'j',
        status: JobStatus.completed,
        serviceTitle: 'Прочистка сифона',
        orderNumber: 'Z-100023',
        street: 'мкр Кайрат 716/16',
        apartment: '149',
        version: 1,
        slot: DateTime(2026, 12, 9, 9),
        slotEnd: DateTime(2026, 12, 9, 10),
      );
      await t.pumpWidget(MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(30), child: JobDetailsCard(job: job, busy: false, onClient: () {}, onCall: () async {}, onDirections: () async {}))),
      ));
      await t.pumpAndSettle();
      final number = t.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('job-order-number')), matching: find.byType(RichText)));
      expect(number.didExceedMaxLines, false);
      expect(number.text.toPlainText(), contains('Z-100023'));
      expect(t.takeException(), isNull);
    });
  }
}
