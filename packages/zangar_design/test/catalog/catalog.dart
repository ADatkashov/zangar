/// Visual catalog of the shared widgets with fictional RU/KK/EN content. Used by the golden and accessibility tests.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

const catalogLocales = ['ru', 'kk', 'en'];

const _text = <String, Map<String, String>>{
  'section': {'ru': 'Популярные услуги', 'kk': 'Танымал қызметтер', 'en': 'Popular services'},
  'all': {'ru': 'Все', 'kk': 'Барлығы', 'en': 'All'},
  'service': {'ru': 'Замена смесителя на кухне', 'kk': 'Ас үйдегі араластырғышты ауыстыру', 'en': 'Kitchen mixer tap replacement'},
  'price': {'ru': 'от 4 000 ₸', 'kk': '4 000 ₸ бастап', 'en': 'from 4 000 ₸'},
  'pending': {'ru': 'Ожидает подтверждения', 'kk': 'Растауды күтуде', 'en': 'Awaiting confirmation'},
  'confirmed': {'ru': 'Подтверждена', 'kk': 'Расталды', 'en': 'Confirmed'},
  'success': {'ru': 'Выполнена', 'kk': 'Орындалды', 'en': 'Completed'},
  'neutral': {'ru': 'Отменена', 'kk': 'Бас тартылды', 'en': 'Cancelled'},
  'address': {'ru': 'Адрес', 'kk': 'Мекенжай', 'en': 'Address'},
  'addressValue': {'ru': 'Алматы, ул. Примерная, 1', 'kk': 'Алматы, Үлгі көшесі, 1', 'en': '1 Sample Street, Almaty'},
  'change': {'ru': 'Изменить', 'kk': 'Өзгерту', 'en': 'Change'},
  'urgent': {'ru': 'Срочный вызов', 'kk': 'Шұғыл шақыру', 'en': 'Urgent visit'},
  'urgentHint': {'ru': 'Мастер приедет в течение двух часов', 'kk': 'Шебер екі сағат ішінде келеді', 'en': 'A specialist arrives within two hours'},
  'search': {'ru': 'Какая услуга нужна?', 'kk': 'Қандай қызмет керек?', 'en': 'What service do you need?'},
  'submit': {'ru': 'Отправить заявку', 'kk': 'Өтінім жіберу', 'en': 'Send request'},
  'back': {'ru': 'Назад', 'kk': 'Артқа', 'en': 'Back'},
  'offline': {'ru': 'Нет соединения', 'kk': 'Байланыс жоқ', 'en': 'No connection'},
  'offlineHint': {'ru': 'Проверьте сеть и повторите', 'kk': 'Желіні тексеріп, қайталаңыз', 'en': 'Check the network and try again'},
  'retry': {'ru': 'Повторить', 'kk': 'Қайталау', 'en': 'Retry'},
};

String tr(String key, String locale) => _text[key]![locale]!;

Future<void> loadCatalogFonts() async {
  Future<void> load(String family, String path) async {
    final bytes = await File(path).readAsBytes();
    await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }

  for (final prefix in ['', 'packages/zangar_design/']) {
    await load('${prefix}Manrope', 'fonts/Manrope-Variable.ttf');
    await load('${prefix}Inter', 'fonts/Inter-Variable.ttf');
  }
  // `flutter test` writes the Material icon font here; without it icons render as boxes.
  const icons = 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) await load('MaterialIcons', icons);
}

Widget catalog({required String locale, required bool dark, double textScale = 1}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(bundledFonts: true),
      darkTheme: zangarDarkTheme(bundledFonts: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: true),
        child: child!,
      ),
      home: Builder(builder: (context) => Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(ZSpace.md), child: _body(context, locale)))),
    );

Widget _body(BuildContext context, String l) {
  const gap = SizedBox(height: ZSpace.md);
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZSectionHeader(title: tr('section', l), action: tr('all', l), onAction: () {}),
          gap,
          ZCard(
            onTap: () {},
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('service', l), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: ZSpace.xs),
                Text(tr('price', l), style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: ZSpace.sm),
                Wrap(
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.sm,
                  children: [
                    for (final kind in [ZStatusKind.pending, ZStatusKind.confirmed, ZStatusKind.success, ZStatusKind.neutral])
                      ZStatusBadge(kind: kind, label: tr(kind.name, l)),
                  ],
                ),
              ],
            ),
          ),
          gap,
          ZSummaryRow(icon: Icons.location_on_outlined, label: tr('address', l), value: tr('addressValue', l), changeLabel: tr('change', l), onChange: () {}),
          gap,
          ZSwitchRow(icon: Icons.bolt_outlined, title: tr('urgent', l), subtitle: tr('urgentHint', l), value: true, onChanged: (_) {}),
          gap,
          TextField(decoration: InputDecoration(hintText: tr('search', l))),
          gap,
          FilledButton(onPressed: () {}, child: Text(tr('submit', l))),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(onPressed: () {}, child: Text(tr('back', l))),
          gap,
          const Row(children: [ZSkeleton(width: 120, height: 16), SizedBox(width: 12), ZSkeleton(width: 80, height: 16)]),
          gap,
          SizedBox(
            height: 280,
            child: ZOfflineState(title: tr('offline', l), message: tr('offlineHint', l), retryLabel: tr('retry', l), onRetry: () {}),
          ),
        ],
      ),
    ),
  );
}

void sizeView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
