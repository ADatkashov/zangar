import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Opt-in design captures (NOT part of the normal run). Set:
///   ZANGAR_SHOTS        output dir
///   ZANGAR_FONTS        Flutter SDK bin/cache/artifacts/material_fonts
///   ZANGAR_DESIGN_FONTS packages/zangar_design/fonts
/// Without them [shotsEnabled] is false and every test using it is skipped.
final String? shotsDir = Platform.environment['ZANGAR_SHOTS'];
bool get shotsEnabled => shotsDir != null && Platform.environment['ZANGAR_FONTS'] != null && Platform.environment['ZANGAR_DESIGN_FONTS'] != null;

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

bool _fontsLoaded = false;

Future<void> loadShotFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final f = Platform.environment['ZANGAR_FONTS'];
  final d = Platform.environment['ZANGAR_DESIGN_FONTS'];
  await _font('MaterialIcons', ['$f/MaterialIcons-Regular.otf']);
  await _font('Roboto', ['$f/Roboto-Regular.ttf', '$f/Roboto-Medium.ttf', '$f/Roboto-Bold.ttf']);
  for (final fam in ['Inter', 'Manrope']) {
    await _font('packages/zangar_design/$fam', ['$d/$fam-Variable.ttf']);
  }
  await _font('packages/zangar_design/Golos Text', [for (final w in ['400Regular', '500Medium', '600SemiBold', '700Bold']) '$d/GolosText_$w.ttf']);
}

/// Reference canvas of the client set: 800x1600 px == 400x800 dp @2x (status bar ~44 dp, home indicator ~34 dp).
const shotLogical = Size(400, 800);

void phoneChrome(WidgetTester t) {
  t.view.padding = const FakeViewPadding(top: 56, bottom: 68);
  t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 68);
  addTearDown(t.view.resetPadding);
  addTearDown(t.view.resetViewPadding);
}

/// Writes `$ZANGAR_SHOTS/$name.png` (pixelRatio 2 => 800x1600 for the standard canvas) from the boundary of [key].
/// With `ZANGAR_DARK=1` the same captures are taken in the system dark theme, suffixed `-dark`.
Future<void> shotOf(WidgetTester t, GlobalKey key, String name, {double pixelRatio = 2, bool settle = true}) async {
  if (Platform.environment['ZANGAR_DARK'] == '1') {
    name = '$name-dark';
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }
  if (settle) await t.pumpAndSettle();
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final bytes = (await image.toByteData(format: ImageByteFormat.png))!;
    Directory(shotsDir!).createSync(recursive: true);
    File('$shotsDir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
