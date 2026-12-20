import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? copied;
  setUp(() {
    copied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  Future<bool?> tapCopy(WidgetTester tester, String text) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) => TextButton(onPressed: () async => result = await ZClipboard.copy(c, text, message: 'Скопировано'), child: const Text('go'))),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump();
    return result;
  }

  testWidgets('copies trimmed text and confirms with a snackbar', (tester) async {
    expect(await tapCopy(tester, '  ул. Абая 1  '), isTrue);
    expect(copied, 'ул. Абая 1');
    expect(find.text('Скопировано'), findsOneWidget);
  });

  testWidgets('refuses empty text', (tester) async {
    expect(await tapCopy(tester, '   '), isFalse);
    expect(copied, isNull);
    expect(find.text('Скопировано'), findsNothing);
  });

  testWidgets('refuses a JWT-shaped token', (tester) async {
    expect(await tapCopy(tester, 'eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxIn0.c2lnbmF0dXJl'), isFalse);
    expect(copied, isNull);
  });

  test('ordinary values are not token-shaped', () {
    for (final v in ['A-1042', 'WELCOME10', 'https://zangar.kz/s/abc', '+7 700 000 00 00']) {
      expect(ZClipboard.looksLikeToken(v), isFalse, reason: v);
    }
  });
}
