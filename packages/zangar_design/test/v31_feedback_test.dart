import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('banners, timeline and metric tile at 320 px and 200 % text, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.work, brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  for (final tone in [ZV31Tone.info, ZV31Tone.warning, ZV31Tone.danger])
                    ZV31Banner(tone: tone, title: 'Нет сети', text: 'Показаны данные на 12:40. Действия недоступны.'),
                  for (final state in ZV31StepState.values)
                    ZV31TimelineItem(title: 'Мастер назначен', state: state, time: '12:40', stateLabel: state.name),
                  ZV31Kpi(label: 'Ожидают решения', value: '3', note: 'старшая 24 мин', onTap: () => taps++),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Ожидают решения'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ожидают решения'));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }
}
