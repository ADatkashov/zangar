import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/ui/unsaved_guard.dart';

class _Form extends StatefulWidget {
  const _Form();
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final text = TextEditingController();
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
        listenable: text,
        dirty: () => text.text.trim().isNotEmpty,
        child: Scaffold(body: TextField(key: const Key('field'), controller: text)),
      );
}

void main() {
  Future<void> open(WidgetTester t, String locale) async {
    t.platformDispatcher.localesTestValue = [Locale(locale)];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (context) => Scaffold(body: TextButton(key: const Key('open'), onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _Form())), child: const Text('go')))),
    ));
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
  }

  testWidgets('an untouched form closes on Back without a warning', (t) async {
    await open(t, 'ru');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsNothing);
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
  });

  testWidgets('a dirty form asks before leaving; Stay keeps the input, Leave closes', (t) async {
    await open(t, 'ru');
    await t.enterText(find.byKey(const Key('field')), 'draft');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    expect(find.text('Выйти без сохранения?'), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsOneWidget);
    expect(find.text('draft'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unsaved-leave')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsNothing);
  });

  testWidgets('clearing the input makes the form clean again', (t) async {
    await open(t, 'en');
    await t.enterText(find.byKey(const Key('field')), 'x');
    await t.enterText(find.byKey(const Key('field')), '');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
    expect(find.byKey(const Key('field')), findsNothing);
  });
}
