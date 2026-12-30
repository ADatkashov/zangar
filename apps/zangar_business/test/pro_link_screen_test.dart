import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/pro_link_screen.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';

const _unlinked = Specialist(id: 'sp-1', name: 'Aidos Zhumabekov', linked: false, active: true, phone: '+7 701 000 00 01');
const _linked = Specialist(id: 'sp-1', name: 'Aidos Zhumabekov', linked: true, active: true, phone: '+7 701 000 00 01');

class _Api extends FakeApi {
  _Api() : super([], team: const [_unlinked]);
  bool offline = false;

  @override
  Future<List<Specialist>> specialists() async {
    if (offline) throw Exception('offline');
    return team;
  }
}

final _s = Strings('en');

Future<void> _pump(WidgetTester t, _Api api) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(900, 2400);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ProLinkScreen(api: api, specialist: _unlinked),
    ),
  );
  await t.pumpAndSettle();
}

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;

Future<void> _refresh(WidgetTester t) async {
  await t.tap(find.byKey(const Key('pro-link-refresh')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('unlinked specialist: status and no company binding', (t) async {
    await _pump(t, _Api());
    expect(_text(t, 'pro-link-phone'), '+7 701 000 00 01');
    expect(_text(t, 'pro-link-status'), _s['notLinked']);
    expect(_text(t, 'pro-link-bind'), '—');
  });

  testWidgets('refresh shows the link accepted in the Pro app', (t) async {
    final api = _Api();
    await _pump(t, api);
    api.team = const [_linked];
    await _refresh(t);
    expect(_text(t, 'pro-link-status'), _s['proActive']);
    expect(_text(t, 'pro-link-bind'), _s['proBindHere']);
  });

  testWidgets('a failed refresh keeps the latest record and the retry reads again', (t) async {
    final api = _Api()..team = const [_linked];
    await _pump(t, api);
    await _refresh(t);
    api.offline = true;
    await _refresh(t);
    expect(_text(t, 'pro-link-status'), _s['proActive']);
    expect(_text(t, 'pro-link-bind'), _s['proBindHere']);
    api
      ..offline = false
      ..team = const [_unlinked];
    await _refresh(t);
    expect(_text(t, 'pro-link-status'), _s['notLinked']);
  });
}
