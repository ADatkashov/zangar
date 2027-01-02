import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/admin/admin_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/marketing/promo_edit_api.dart';
import 'package:zangar_control/shell/nested_body.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_center_wired_test.dart' show FakeCenter;
import 'marketing_test.dart' show FakeBanners;

class FakePromos implements PromoEditApi {
  FakePromos({this.active = true, this.redemptions = 0});
  bool active;
  int redemptions;
  Object? saveError;
  final calls = <String>[];
  PromoEdit? sent;

  Map<String, dynamic> get _view => {
    'id': 'p1',
    'code': 'HOME10',
    'kind': 'percent',
    'value': 10,
    'audienceRule': 'any',
    'serviceCode': null,
    'minOrderTenge': 10000,
    'maxDiscountTenge': null,
    'startsAt': '2026-12-01T00:00:00.123456Z',
    'endsAt': '2099-12-31T23:59:00Z',
    'totalLimit': 500,
    'perUserLimit': 1,
    'budgetTenge': null,
    'reservedTenge': 0,
    'spentTenge': 0,
    'funding': 'platform',
    'stackable': false,
    'active': active,
    'redemptions': redemptions,
  };

  @override
  Future<Map<String, dynamic>> get(String id) async => _view;

  @override
  Future<Map<String, dynamic>> update(String id, PromoEdit edit) async {
    if (saveError != null) throw saveError!;
    calls.add('update');
    sent = edit;
    return _view;
  }

  @override
  Future<Map<String, dynamic>> create(String code, PromoEdit edit) async {
    if (saveError != null) throw saveError!;
    calls.add('create:$code');
    sent = edit;
    return _view;
  }

  @override
  Future<Map<String, dynamic>> activate(String id) async {
    calls.add('activate');
    active = true;
    return _view;
  }

  @override
  Future<Map<String, dynamic>> deactivate(String id) async {
    calls.add('deactivate');
    active = false;
    return _view;
  }
}

Future<void> _pump(
  WidgetTester t,
  FakePromos p, {
  ControlAccess? access,
  Size size = const Size(390, 1800),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          access == null ? child! : AccessScope(access: access, child: child!),
      home: MarketingScreen(
        api: FakeBanners(),
        center: FakeCenter(),
        promoEdit: p,
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('mkt-tab-2')));
  await t.pumpAndSettle();
}

Future<void> _openCard(WidgetTester t) async {
  await t.tap(find.byKey(const Key('mp-row-p1')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('card: terms, deactivate with confirmation, then activate', (
    t,
  ) async {
    final p = FakePromos();
    await _pump(t, p);
    await _openCard(t);
    expect(find.text('HOME10'), findsWidgets);
    await t.tap(find.byKey(const Key('pr-deactivate')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pr-deactivate-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pr-edit')), findsNothing);
    await t.tap(find.byKey(const Key('pr-activate')));
    await t.pumpAndSettle();
    expect(p.calls, ['deactivate', 'activate']);
  });

  testWidgets(
    'edit of a used code locks the discount terms and keeps the stored start',
    (t) async {
      final p = FakePromos(redemptions: 3);
      await _pump(t, p);
      await _openCard(t);
      await t.tap(find.byKey(const Key('pr-edit')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pr-locked')), findsOneWidget);
      expect(
        t.widget<TextField>(find.byKey(const Key('pr-f-value'))).enabled,
        isFalse,
      );
      await t.enterText(find.byKey(const Key('pr-f-total')), '600');
      await t.pump();
      await t.ensureVisible(find.byKey(const Key('pr-save')));
      await t.tap(find.byKey(const Key('pr-save')));
      await t.pumpAndSettle();
      expect(p.sent!.totalLimit, 600);
      expect(
        p.sent!.startsAt.toUtc(),
        DateTime.parse('2026-12-01T00:00:00.123456Z'),
      );
    },
  );

  testWidgets('phone promo form takes the shell tabs away, a wider one keeps them (9630:427172)', (t) async {
    for (final (width, expected) in [(390.0, NestedPage.ownTabs), (700.0, NestedPage.pushed)]) {
      t.view.physicalSize = Size(width, 1800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final detail = ValueNotifier(NestedPage.none);
      addTearDown(detail.dispose);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(
        theme: zangarLightTheme(),
        home: NestedBody(
          navigatorKey: GlobalKey<NavigatorState>(),
          detail: detail,
          child: Material(child: MarketingScreen(api: FakeBanners(), center: FakeCenter(), promoEdit: FakePromos())),
        ),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mkt-tab-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mkt-create-promo')));
      await t.pumpAndSettle();
      expect(detail.value, expected, reason: '$width');
    }
  });

  testWidgets('create: invalid until complete; a server refusal is explained', (
    t,
  ) async {
    final p = FakePromos()
      ..saveError = const ControlApiException(409, 'promo_code_exists', null);
    await _pump(t, p);
    await t.tap(find.byKey(const Key('mkt-create-promo')));
    await t.pumpAndSettle();
    FilledButton save() =>
        t.widget<FilledButton>(find.byKey(const Key('pr-save')));
    expect(save().onPressed, isNull);
    await t.enterText(find.byKey(const Key('pr-f-code')), 'NEW10');
    await t.enterText(find.byKey(const Key('pr-f-value')), '10');
    for (final key in ['pr-f-starts', 'pr-f-ends']) {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.text('ОК'));
      await t.pumpAndSettle();
      await t.tap(find.text('ОК'));
      await t.pumpAndSettle();
    }
    // Both pickers default to today: 00:00 to 23:59.
    expect(save().onPressed, isNotNull);
    await t.ensureVisible(find.byKey(const Key('pr-save')));
    await t.tap(find.byKey(const Key('pr-save')));
    await t.pumpAndSettle();
    expect(find.text('Такой код уже есть'), findsOneWidget);
    p.saveError = null;
    await t.tap(find.byKey(const Key('pr-save')));
    await t.pumpAndSettle();
    expect(p.calls, ['create:NEW10']);
  });

  testWidgets('without CATALOG_WRITE there is no create, edit or deactivate', (
    t,
  ) async {
    final access = ControlAccess()
      ..me = parseOperatorMe({
        'subject': 's',
        'role': 'support',
        'bootstrap': false,
        'permissions': <String>[],
      });
    addTearDown(access.dispose);
    await _pump(t, FakePromos(), access: access);
    expect(find.byKey(const Key('mkt-create-promo')), findsNothing);
    await _openCard(t);
    expect(find.byKey(const Key('pr-edit')), findsNothing);
    expect(find.byKey(const Key('pr-deactivate')), findsNothing);
  });
}
