import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/scope.dart';
import 'booking_test.dart' show FakeBackend, electrician, signedIn;
import 'support.dart' show Harness;
import 'ui_test.dart' show openPhoneSignIn, settle;
import 'support/shell_steps.dart';

/// Opt-in screenshot generator for the Stitch comparison (design/super-app). NOT part of the normal run:
///   ZANGAR_SHOTS=OUT_DIR ZANGAR_FONTS=FLUTTER_SDK/bin/cache/artifacts/material_fonts ZANGAR_DESIGN_FONTS=REPO/packages/zangar_design/fonts flutter test test/stitch_compare_test.dart
/// Renders the real Super App shell (REAL Inter/Manrope from the design package) with TEST data from FakeBackend, 390x844 @2x like Stitch.
Future<void> _load(String family, String file) async {
  final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(File(file).readAsBytesSync()))));
  await l.load();
}

void main() {
  final out = Platform.environment['ZANGAR_SHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final design = Platform.environment['ZANGAR_DESIGN_FONTS'];
  final skip = out == null || fonts == null || design == null;

  for (final dark in [false, true]) {
    testWidgets('super app shell screens ${dark ? 'dark' : 'light'}', skip: skip, (t) async {
      await _load('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
      await _load('Inter', '$design/Inter-Variable.ttf');
      await _load('Manrope', '$design/Manrope-Variable.ttf');
      if (dark) {
        t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      final suffix = dark ? '-dark' : '';
      final key = GlobalKey();
      Future<void> shot(String id) async {
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as dynamic;
          final image = await boundary.toImage(pixelRatio: 2.0);
          final bytes = await image.toByteData(format: ImageByteFormat.png);
          File('$out/flutter-$id$suffix.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(780, 1688);
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      final auth = Harness();
      await t.pumpWidget(RepaintBoundary(key: key, child: ZangarApp(controller: auth.controller)));
      await auth.controller.bootstrap();
      await settle(t);
      await openPhoneSignIn(t);
      await shot('phone');
      await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
      await t.pump();
      await t.tap(find.byKey(const Key('sign-in')));
      await settle(t);
      await t.enterText(find.byKey(const Key('code-field')), '4829');
      await t.pump();
      await shot('sms');

      // Unmount the signed-out app before using the independent shell harness.
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();

      final b = FakeBackend(services: [electrician]);
      final order = BookingRequest(
        id: 'stitch-active',
        draft: BookingDraft(service: electrician, slot: DateTime(2026, 12, 7, 11), street: 'Толе би'),
        status: BookingStatus.confirmed,
      );
      await signedIn(t, b, size: const Size(390, 844), wrap: (c) => RepaintBoundary(key: key, child: c), openServices: false);
      await shot('home');
      await openCatalogTab(t);
      await shot('services');
      b.orders = [order];
      await t.tap(find.byKey(const Key('tab-requests')));
      await shot('orders');
      await t.tap(find.text('Профиль'));
      await t.pumpAndSettle();
      await shot('profile');
      final book = ShellScope.of(t.element(find.byKey(const Key('profile-card')))).addresses;
      await book.save(label: 'Дом', street: 'пр. Аль-Фараби, 77/8', apartment: '12');
      await book.save(label: 'Работа', street: 'ул. Достык, 5', apartment: '');
      await t.tap(find.byKey(const Key('menu-addresses')));
      await t.pumpAndSettle();
      await shot('addresses');
      await t.tap(find.byKey(const Key('checkout-back')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('menu-support')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-create')), findsOneWidget);
      await shot('support');
    });
  }
}
