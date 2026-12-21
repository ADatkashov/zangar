import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/home_shell.dart';

import 'service_fixtures.dart' show FakeServices;
import 'order_fixtures.dart' show FakeApi;

Future<void> _loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

/// Opt-in Stitch captures with the shared fonts and test requests.
/// Set ZANGAR_SHOTS, ZANGAR_FONTS and ZANGAR_DESIGN_FONTS before running.
void main() {
  final output = Platform.environment['ZANGAR_SHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final designFonts = Platform.environment['ZANGAR_DESIGN_FONTS'];

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'capture Business requests in ${mode.name}',
      skip: output == null || fonts == null || designFonts == null,
      (t) async {
        await _loadFont('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
        await _loadFont('Inter', '$designFonts/Inter-Variable.ttf');
        await _loadFont('Manrope', '$designFonts/Manrope-Variable.ttf');
        t.view.devicePixelRatio = 2;
        t.view.physicalSize = const Size(780, 1688);
        addTearDown(t.view.reset);
        final key = GlobalKey();
        final api = FakeApi([
          Order(
            id: 'new',
            status: OrderStatus.pending,
            serviceTitle: 'Замена смесителя',
            slot: DateTime(2026, 12, 8, 18),
            street: 'пр. Аль-Фараби, 77/8',
            apartment: '12',
            version: 1,
          ),
          Order(
            id: 'ready',
            status: OrderStatus.confirmed,
            serviceTitle: 'Установка розетки',
            slot: DateTime(2026, 12, 9, 10),
            street: 'ул. Достык, 5',
            apartment: '3',
            note: 'Второй подъезд, 3 этаж',
            version: 1,
          ),
          Order(
            id: 'assigned',
            status: OrderStatus.assigned,
            serviceTitle: 'Прочистка засора',
            slot: DateTime(2026, 12, 10, 14),
            street: 'ул. Сатпаева, 20',
            apartment: '7',
            specialistId: 'sp1',
            specialistName: 'Ерлан',
            version: 2,
          ),
        ]);

        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('ru'),
              supportedLocales: const [
                Locale('ru'),
                Locale('kk'),
                Locale('en'),
              ],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: zangarLightTheme(),
              darkTheme: zangarDarkTheme(),
              themeMode: mode,
              home: HomeShell(
                api: api,
                services: FakeServices(),
                onSignOut: () {},
              ),
            ),
          ),
        );
        Future<void> capture(String screen) async {
          await t.pumpAndSettle();
          await t.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(format: ImageByteFormat.png);
            File('$output/business-$screen-${mode.name}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await capture('overview');
        await t.tap(find.byKey(const Key('tab-queue')));
        await capture('queue');
        await t.tap(find.text('Установка розетки'));
        await capture('details');
        await t.tap(find.byKey(const Key('action-assign')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('pick-sp1')));
        await capture('assignment');
      },
    );
  }
}
