import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';

/// Opt-in design captures: set ZANGAR_SHOTS (output dir), ZANGAR_FONTS
/// (Flutter material_fonts dir) and ZANGAR_DESIGN_FONTS (packages/zangar_design/fonts).
/// Without them the helpers are no-ops, so normal `flutter test` is unaffected.
final String? shotsDir = Platform.environment['ZANGAR_SHOTS'];
bool get shotsEnabled =>
    shotsDir != null &&
    Platform.environment['ZANGAR_FONTS'] != null &&
    Platform.environment['ZANGAR_DESIGN_FONTS'] != null;

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

Future<void> loadShotFonts() async {
  await _font(
    'MaterialIcons',
    '${Platform.environment['ZANGAR_FONTS']}/MaterialIcons-Regular.otf',
  );
  final d = Platform.environment['ZANGAR_DESIGN_FONTS'];
  await _font('Inter', '$d/Inter-Variable.ttf');
  await _font('Manrope', '$d/Manrope-Variable.ttf');
  // The shared Design V2 widgets name the fonts with their package.
  await _font('packages/zangar_design/Inter', '$d/Inter-Variable.ttf');
  await _font('packages/zangar_design/Manrope', '$d/Manrope-Variable.ttf');
  // V3.1 text: Golos Text, one file per weight.
  final golos = FontLoader('packages/zangar_design/Golos Text');
  for (final w in ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
    golos.addFont(Future.value(ByteData.sublistView(File('$d/GolosText_$w.ttf').readAsBytesSync())));
  }
  await golos.load();
}

/// Renders [screen] in the Pro theme at [logical] size x dpr 2 (reference
/// 1024x1536 ref == 512x768 logical (2 px/dp: standard Material sizes match the mocks at this canvas)) and writes `$ZANGAR_SHOTS/$name.png`.
Future<void> captureScreen(
  WidgetTester t,
  String name,
  Widget screen, {
  Size logical = const Size(512, 768),
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('ru'),
  double textScale = 1,
  double statusInset = 0,
  Future<void> Function(WidgetTester)? settle,
}) async {
  await loadShotFonts();
  // ZANGAR_DARK=1 re-renders every capture in dark mode (files get a _dark suffix).
  final forceDark = Platform.environment['ZANGAR_DARK'] == '1';
  if (forceDark) {
    mode = ThemeMode.dark;
    name = '${name}_dark';
  }
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = logical * 2;
  addTearDown(t.view.reset);
  final key = GlobalKey();
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: proLightTheme(),
        darkTheme: proDarkTheme(),
        themeMode: mode,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
            textScaler: TextScaler.linear(textScale),
            padding: EdgeInsets.only(top: statusInset),
            viewPadding: EdgeInsets.only(top: statusInset),
          ),
          child: w!,
        ),
        home: screen,
      ),
    ),
  );
  if (settle != null) {
    await settle(t);
  } else {
    await t.pumpAndSettle();
  }
  // Asset images decode outside the test's fake clock.
  await t.runAsync(() async {
    for (final image in find.byType(Image).evaluate()) {
      await precacheImage((image.widget as Image).image, image);
    }
  });
  await t.pump();
  await t.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1024 / logical.width);
    final bytes = (await image.toByteData(format: ImageByteFormat.png))!;
    Directory(shotsDir!).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
