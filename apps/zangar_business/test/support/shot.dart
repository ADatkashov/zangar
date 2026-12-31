import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';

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
<<<<<<< HEAD
  await _font('Inter', '$d/Inter-Variable.ttf');
  await _font('Manrope', '$d/Manrope-Variable.ttf');
  final golos = FontLoader('packages/zangar_design/Golos Text');
  for (final weight in const ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
    golos.addFont(Future.value(ByteData.sublistView(File('$d/GolosText_$weight.ttf').readAsBytesSync())));
  }
  await golos.load();
=======
  // Only the package names: the app must not depend on a family the harness alone provides.
  await _font('packages/zangar_design/Inter', '$d/Inter-Variable.ttf');
  await _font('packages/zangar_design/Manrope', '$d/Manrope-Variable.ttf');
>>>>>>> d421e339 (fix(business): use the fonts bundled with the design package)
}

/// Renders [screen] in the Pro theme at [logical] size x dpr 2 (reference
/// 800x1600 ref == 512x1024 logical (calibrated like Pro) (2 px/dp: standard Material sizes match the mocks at this canvas)) and writes `$ZANGAR_SHOTS/$name.png`.
Future<void> captureScreen(
  WidgetTester t,
  String name,
  Widget screen, {
  Size logical = const Size(512, 1024),
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('ru'),
  double textScale = 1,
  Future<void> Function(WidgetTester)? settle,
}) async {
  await loadShotFonts();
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
        theme: businessLightTheme(),
        darkTheme: businessDarkTheme(),
        themeMode: mode,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(
                textScaler: TextScaler.linear(textScale),
                padding: const EdgeInsets.only(top: 24, bottom: 10),
                viewPadding: const EdgeInsets.only(top: 24, bottom: 10),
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
  await t.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 800 / logical.width);
    final bytes = (await image.toByteData(format: ImageByteFormat.png))!;
    Directory(shotsDir!).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
