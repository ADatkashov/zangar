import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  testWidgets(
    '403 desktop layout stays consistent with the reviewed Control capture',
    (t) async {
      for (final entry in {
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        for (final family in ['Inter', 'Manrope'])
          family: 'packages/zangar_design/fonts/$family-Variable.ttf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(rootBundle.load(entry.value));
        await loader.load();
      }
      // The V3.1 family the screen is set in.
      final golos = FontLoader('packages/zangar_design/Golos Text');
      for (final face in ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
        golos.addFont(rootBundle.load('packages/zangar_design/fonts/GolosText_$face.ttf'));
      }
      await golos.load();
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(1487, 1058) * 2;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: zangarLightTheme(),
            darkTheme: zangarDarkTheme(),
            themeMode: ThemeMode.light,
            home: AccessDeniedScreen(onHome: () {}, onSettings: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byKey(key),
        matchesGoldenFile(
          '../../../docs/control/captures/ctrl-access-denied-light.png',
        ),
      );
    },
  );
}
