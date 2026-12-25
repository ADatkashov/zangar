import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _app({ThemeMode mode = ThemeMode.light}) => MaterialApp(
  theme: ThemeData(),
  darkTheme: ThemeData(brightness: Brightness.dark),
  themeMode: mode,
  locale: const Locale('kk'),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => ZIosAdaptations(child: child!),
  home: const Scaffold(
    body: Column(
      children: [
        TextField(keyboardType: TextInputType.number),
        SizedBox(height: 200, child: Text('empty')),
      ],
    ),
  ),
);

bool _hasFocus(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

void main() {
  testWidgets('tapping empty space closes the number pad on iOS', (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_hasFocus(tester), isTrue);
    await tester.tap(find.text('empty'));
    await tester.pump();
    expect(_hasFocus(tester), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android keeps the focus', (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.text('empty'));
    await tester.pump();
    expect(_hasFocus(tester), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('status bar text follows the app theme on iOS', (tester) async {
    await tester.pumpWidget(_app(mode: ThemeMode.dark));
    await tester.pumpAndSettle();
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.descendant(of: find.byType(ZIosAdaptations), matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>)).first,
    );
    expect(region.value.statusBarBrightness, Brightness.dark);
    expect(region.value.systemNavigationBarColor, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Kazakh text selection menu works on iOS', (tester) async {
    await tester.pumpWidget(_app());
    await tester.enterText(find.byType(TextField), '12345');
    await tester.pump();
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    state.selectAll(SelectionChangedCause.longPress);
    await tester.pump();
    expect(state.showToolbar(), isTrue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
