import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/marketing/promo_edit_api.dart';
import 'package:zangar_control/ui/marketing/promo_form.dart';
import 'package:zangar_design/zangar_design.dart';

class _Api implements PromoEditApi, PromoPartnerSource {
  @override
  Future<List<({String id, String name})>> fundingPartners() async => [(id: 'p1', name: 'ТОО Мастер')];

  @override
  Future<Map<String, dynamic>> createFor(String partnerId, String code, PromoEdit edit) async => const {};

  @override
  Object? noSuchMethod(Invocation invocation) => throw StateError('unexpected ${invocation.memberName}');
}

void main() {
  testWidgets('a new code asks which partner funds it', (t) async {
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: PromoForm(api: api)),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pr-f-partner')), findsOneWidget);
    await t.tap(find.byKey(const Key('pr-f-partner')));
    await t.pumpAndSettle();
    await t.tap(find.text('ТОО Мастер').last);
    await t.pumpAndSettle();
    expect(find.text('ТОО Мастер'), findsOneWidget);
  });
}
