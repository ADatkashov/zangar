import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_frame.dart';
import 'package:zangar_business/ui/unsaved_changes_guard.dart';

/// Regression checks for the central Back handling (system Back, iOS swipe, in-app arrow all go through PopScope).
Widget _app(Widget home) => MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            key: const Key('open'),
            onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => home)),
            child: const Text('root'),
          ),
        ),
      ),
    );

void main() {
  group('UnsavedChangesGuard', () {
    testWidgets('clean form leaves immediately on system Back', (t) async {
      final c = TextEditingController(text: 'a');
      await t.pumpWidget(_app(UnsavedChangesGuard(controllers: [c], child: Scaffold(body: TextField(controller: c)))));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const Key('discard-leave')), findsNothing);
    });

    testWidgets('dirty form asks; stay keeps the form, leave pops it', (t) async {
      final c = TextEditingController(text: 'a');
      await t.pumpWidget(_app(UnsavedChangesGuard(controllers: [c], child: Scaffold(body: TextField(controller: c)))));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'changed');
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('discard-stay')), findsOneWidget);
      await t.tap(find.byKey(const Key('discard-stay')));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const Key('discard-stay')), findsNothing);
      // system Back while the dialog is open closes the dialog first, not the form
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('discard-leave')), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('discard-leave')), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('discard-leave')));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('programmatic pop after save is not blocked', (t) async {
      final c = TextEditingController(text: 'a');
      await t.pumpWidget(_app(UnsavedChangesGuard(
        controllers: [c],
        child: Builder(builder: (ctx) => Scaffold(body: Column(children: [
          TextField(controller: c),
          TextButton(key: const Key('save'), onPressed: () => Navigator.of(ctx).pop(), child: const Text('save')),
        ]))),
      )));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'changed');
      await t.tap(find.byKey(const Key('save')));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('OnboardingFrame', () {
    testWidgets('system Back runs onBack instead of leaving the route', (t) async {
      var backs = 0;
      await t.pumpWidget(_app(OnboardingFrame(title: 'T', onBack: () => backs++, children: const [Text('step')])));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(backs, 1);
      expect(find.text('step'), findsOneWidget);
    });

    testWidgets('swallowBack ignores system Back while busy', (t) async {
      var backs = 0;
      await t.pumpWidget(_app(OnboardingFrame(title: 'T', swallowBack: true, onBack: () => backs++, children: const [Text('step')])));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('step'), findsOneWidget);
    });

    testWidgets('first step (no onBack) may be left', (t) async {
      await t.pumpWidget(_app(const OnboardingFrame(title: 'T', children: [Text('step')])));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('step'), findsNothing);
    });
  });
}
