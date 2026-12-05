import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _gallery(bool dark) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: zangarLightTheme(),
  darkTheme: zangarDarkTheme(),
  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  home: Builder(
    builder: (context) {
      final t = Theme.of(context).textTheme;
      return Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Замена смесителя', style: t.titleLarge),
            const SizedBox(height: 4),
            Text('Қазақша: әғқңөұүһі · от 4 000 ₸', style: t.bodySmall),
            const SizedBox(height: 16),
            ZCard(
              onTap: () {},
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Установка унитаза', style: t.titleMedium),
                  const SizedBox(height: 4),
                  Text('Монтаж и подключение к воде', style: t.bodyMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (k, l) in [
                        (ZStatusKind.pending, 'Ожидает подтверждения'),
                        (ZStatusKind.confirmed, 'Подтверждена'),
                        (ZStatusKind.success, 'Выполнена'),
                        (ZStatusKind.neutral, 'Отменена'),
                        (ZStatusKind.declined, 'Отклонена'),
                        (ZStatusKind.danger, 'Ошибка'),
                      ])
                        ZStatusBadge(kind: k, label: l),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const TextField(
              decoration: InputDecoration(hintText: 'Какая услуга нужна?'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {},
              child: const Text('Отправить заявку'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () {}, child: const Text('Назад')),
            const SizedBox(height: 16),
            const Row(
              children: [
                ZSkeleton(width: 120, height: 16),
                SizedBox(width: 12),
                ZSkeleton(width: 80, height: 16),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: ZOfflineState(
                title: 'Нет соединения',
                message: 'Проверьте сеть и повторите',
                retryLabel: 'Повторить',
                onRetry: () {},
              ),
            ),
          ],
        ),
      );
    },
  ),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('Manrope', 'fonts/Manrope-Variable.ttf');
    await _loadFont('Inter', 'fonts/Inter-Variable.ttf');
    // `flutter test` writes the Material icon font here; without it icons render as boxes in goldens.
    const icons = 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await _loadFont('MaterialIcons', icons);
  });

  for (final dark in [false, true]) {
    testWidgets('gallery ${dark ? 'dark' : 'light'} golden', (tester) async {
      tester.view.physicalSize = const Size(780, 1500);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_gallery(dark));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/gallery_${dark ? 'dark' : 'light'}.png'),
      );
    });
  }
}
