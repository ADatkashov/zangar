import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support_test.dart' show FakeSupport, request;
import 'ui_test.dart' show FakeApi, dispute;

Future<void> _loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

/// Opt-in Stitch captures with the shared fonts and test disputes.
/// Set ZANGAR_SHOTS, ZANGAR_FONTS and ZANGAR_DESIGN_FONTS before running.
void main() {
  final output = Platform.environment['ZANGAR_SHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final designFonts = Platform.environment['ZANGAR_DESIGN_FONTS'];

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'capture Control queues in ${mode.name}',
      skip: output == null || fonts == null || designFonts == null,
      (t) async {
        await _loadFont('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
        await _loadFont('Inter', '$designFonts/Inter-Variable.ttf');
        await _loadFont('Manrope', '$designFonts/Manrope-Variable.ttf');
        t.view.devicePixelRatio = 2;
        t.view.physicalSize = const Size(2400, 1600);
        addTearDown(t.view.reset);
        final key = GlobalKey();
        final api = FakeApi([
          dispute(id: '4a2691ee-14d0-4a59-8401-2da8409b0a01'),
          dispute(id: '4a2691ee-14d0-4a59-8401-2da8409b0a02', reason: 'price'),
          dispute(
            id: '4a2691ee-14d0-4a59-8401-2da8409b0a03',
            reason: 'quality',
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
              home: ControlShell(
                api: api,
                partners: FakePartners(),
                support: FakeSupport([request()]),
                settings: AppSettings(),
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
            File('$output/control-$screen-${mode.name}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await capture('overview');
        await t.tap(find.byKey(const Key('tab-disputes-support')));
        await capture('disputes');
        await t.tap(
          find.byKey(const Key('dispute-4a2691ee-14d0-4a59-8401-2da8409b0a01')),
        );
        await capture('decision');
      },
    );
  }
}
