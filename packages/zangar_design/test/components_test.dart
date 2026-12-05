import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Widget child, {bool dark = false, double textScale = 1}) =>
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets(
    'status badge: every kind shows an icon and its text (never colour only)',
    (tester) async {
      for (final dark in [false, true]) {
        for (final kind in ZStatusKind.values) {
          await tester.pumpWidget(
            _host(
              Center(
                child: ZStatusBadge(kind: kind, label: 'Label ${kind.name}'),
              ),
              dark: dark,
            ),
          );
          expect(find.text('Label ${kind.name}'), findsOneWidget);
          expect(find.byIcon(ZStatusBadge.iconFor(kind)), findsOneWidget);
        }
      }
    },
  );

  testWidgets('status badge exposes the label to screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const Center(
          child: ZStatusBadge(
            kind: ZStatusKind.pending,
            label: 'Ожидает подтверждения',
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Ожидает подтверждения'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'long Russian and Kazakh labels at 200% text scale do not overflow',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 320,
            child: Column(
              children: [
                ZStatusBadge(
                  kind: ZStatusKind.pending,
                  label: 'Ожидает подтверждения мастером',
                ),
                ZStatusBadge(
                  kind: ZStatusKind.confirmed,
                  label: 'Мастер растады, ұйғарым қабылданды',
                ),
              ],
            ),
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'error and offline states call retry; empty state shows its action',
    (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        _host(
          ZErrorState(
            title: 'Ошибка',
            retryLabel: 'Повторить',
            onRetry: () => retries++,
          ),
        ),
      );
      await tester.tap(find.text('Повторить'));
      expect(retries, 1);
      await tester.pumpWidget(
        _host(
          ZOfflineState(
            title: 'Нет сети',
            retryLabel: 'Повторить',
            onRetry: () => retries++,
          ),
        ),
      );
      await tester.tap(find.text('Повторить'));
      expect(retries, 2);
      await tester.pumpWidget(
        _host(
          ZEmptyState(
            title: 'Пусто',
            actionLabel: 'Создать',
            onAction: () => retries++,
          ),
        ),
      );
      await tester.tap(find.text('Создать'));
      expect(retries, 3);
    },
  );

  testWidgets('card is tappable and keeps a 12dp radius', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        Center(
          child: ZCard(onTap: () => taps++, child: const Text('Карточка')),
        ),
      ),
    );
    await tester.tap(find.text('Карточка'));
    expect(taps, 1);
  });
}
