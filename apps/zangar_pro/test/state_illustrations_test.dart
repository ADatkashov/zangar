import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/ui/pro_centered_state.dart';
import 'package:zangar_pro/ui/state_illustrations.dart';

import 'support/capture_fixtures.dart';
import 'support/shot.dart';

Widget _screen(Widget art, String title) => Scaffold(
  body: ProCenteredState(
    illustration: art,
    title: title,
    message: 'Описание состояния',
    child: FilledButton(onPressed: () {}, child: const Text('Повторить')),
  ),
);

void main() {
  const arts = <String, Widget>{
    'orders-assigned': ProOrdersStateIllustration(ProOrdersArt.assigned),
    'orders-active': ProOrdersStateIllustration(ProOrdersArt.active),
    'orders-history': ProOrdersStateIllustration(ProOrdersArt.history),
    'bell': ProBellStateIllustration(),
    'reviews': ProReviewsStateIllustration(),
    'offline': ProOfflineStateIllustration(),
    'server': ProServerStateIllustration(),
  };

  for (final e in arts.entries) {
    testWidgets('state illustration ${e.key} renders without exceptions in light, dark and 320dp', (t) async {
      for (final (mode, size) in const [
        (ThemeMode.light, Size(390, 800)),
        (ThemeMode.dark, Size(390, 800)),
        (ThemeMode.light, Size(320, 640)),
      ]) {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            themeMode: mode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            home: _screen(e.value, 'Заголовок'),
          ),
        );
        expect(find.byType(CustomPaint), findsWidgets);
        expect(t.takeException(), isNull);
      }
    });
  }

  testWidgets('capture state illustrations', skip: !shotsEnabled, (t) async {
    for (final e in arts.entries) {
      await trio(t, 'stateart-${e.key}', () => _screen(e.value, 'Заголовок состояния'));
    }
  });
}
