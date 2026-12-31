import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/control_theme.dart';
import 'package:zangar_design/zangar_design.dart';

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
  await _font('packages/zangar_design/Manrope', '$d/Manrope-Variable.ttf');
  await _font('packages/zangar_design/Inter', '$d/Inter-Variable.ttf');
  final golos = FontLoader('packages/zangar_design/Golos Text');
  for (final f in Directory(d!).listSync().whereType<File>().where((f) => f.path.contains('GolosText_'))) {
    golos.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await golos.load();
}

/// Renders [screen] in the ZANGAR theme at [logical] size and writes
/// `$ZANGAR_SHOTS/$name.png` at one pixel per logical pixel.
Future<void> captureScreen(
  WidgetTester t,
  String name,
  Widget screen, {
  Size logical = const Size(1672, 941),
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('ru'),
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
        theme: controlTheme(zangarLightTheme()),
        darkTheme: controlTheme(zangarDarkTheme()),
        themeMode: mode,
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
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    addTearDown(image.dispose);
    expect(Size(image.width.toDouble(), image.height.toDouble()), logical);
    final bytes = (await image.toByteData(format: ImageByteFormat.png))!;
    Directory(shotsDir!).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
