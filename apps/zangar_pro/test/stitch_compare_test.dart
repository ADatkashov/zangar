import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

Future<void> _loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

/// Opt-in Stitch captures with the shared fonts and test jobs.
/// Set ZANGAR_SHOTS, ZANGAR_FONTS and ZANGAR_DESIGN_FONTS before running.
void main() {
  final output = Platform.environment['ZANGAR_SHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final designFonts = Platform.environment['ZANGAR_DESIGN_FONTS'];

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'capture Pro jobs in ${mode.name}',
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
          job(JobStatus.assigned, id: 'new', title: 'Замена смесителя'),
          job(JobStatus.enRoute, id: 'route', title: 'Установка розетки'),
          job(JobStatus.inProgress, id: 'work', title: 'Прочистка засора'),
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
              home: ProShell(
                api: api,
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
            File('$output/pro-$screen-${mode.name}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        Future<void> tap(String key) async {
          final target = find.byKey(Key(key));
          expect(target, findsOneWidget);
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
        }

        await t.pumpAndSettle();
        await tap('tab-orders');
        await capture('jobs');
        await tap('job-new');
        expect(find.byKey(const Key('job-back')), findsOneWidget);
        await capture('assigned');
        await tap('job-back');
        await tap('job-work');
        expect(find.byKey(const Key('job-back')), findsOneWidget);
        await capture('in-progress');
      },
    );
  }
}
