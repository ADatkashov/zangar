import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/applications/applications_screen.dart';
import 'package:zangar_control/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

/// The real [ApplicationsApi] over an in-memory backend: what the screen sends is what is asserted.
class _Backend {
  String status = 'SUBMITTED';
  bool fail = false;
  int count = 1;
  final decisions = <Map<String, dynamic>>[];
  final paths = <String>[];

  late final api = ApplicationsApi(baseUrl: 'https://control.test', send: _send);

  Map<String, dynamic> get _application => {
    'id': 'a1',
    'submissionId': 's1',
    'status': status,
    'company': {'officialName': 'Master LLP', 'legalForm': 'LLP'},
    'profile': {'tradeName': 'Master', 'city': 'almaty'},
    'representative': {'firstName': 'Aidos'},
  };

  Future<http.Response> _send(http.BaseRequest Function() build) async {
    final request = build() as http.Request;
    final path = request.url.path.replaceFirst('/api/v1/control/business-applications', '');
    paths.add('${request.method} $path?${request.url.query}');
    if (fail) return http.Response('{}', 500);
    Object body = switch (path) {
      '' => [for (var i = 0; i < count; i++) _application],
      '/a1/history' => [
        {'status': 'SUBMITTED', 'occurredAt': '2026-12-20T10:00:00Z'},
      ],
      _ => _application,
    };
    if (path == '/a1/decision') {
      final decision = jsonDecode(request.body) as Map<String, dynamic>;
      decisions.add(decision);
      status = switch (decision['action']) {
        'START' => 'UNDER_REVIEW',
        'APPROVE' => 'APPROVED',
        _ => 'REJECTED',
      };
      body = _application;
    }
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  }
}

final _s = Strings('en');

Future<void> _pump(WidgetTester t, _Backend backend) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(900, 2400);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ApplicationsScreen(api: backend.api)),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder finder) async {
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('list: empty state', (t) async {
    await _pump(t, _Backend()..count = 0);
    expect(find.text(_s['applicationEmpty']), findsOneWidget);
  });

  testWidgets('list: a failed load offers a retry that reloads', (t) async {
    final backend = _Backend()..fail = true;
    await _pump(t, backend);
    backend.fail = false;
    await _tap(t, find.text(_s['retry']));
    expect(find.text('Master LLP'), findsOneWidget);
  });

  testWidgets('list: a full page pages forward', (t) async {
    final backend = _Backend()..count = 50;
    await _pump(t, backend);
    await t.scrollUntilVisible(find.text(_s['applicationNext']), 600);
    await _tap(t, find.text(_s['applicationNext']));
    expect(backend.paths.last, 'GET ?page=1&size=50');
  });

  testWidgets('review: start, then approval only after authority is confirmed', (t) async {
    final backend = _Backend();
    await _pump(t, backend);
    await _tap(t, find.text('Master LLP'));
    await _tap(t, find.widgetWithText(FilledButton, _s['applicationStart']));
    final approve = find.widgetWithText(FilledButton, _s['applicationApprove']);
    expect(t.widget<FilledButton>(approve).onPressed, isNull);
    await _tap(t, find.byType(CheckboxListTile));
    await _tap(t, approve);
    expect(backend.decisions.map((d) => (d['action'], d['authorityVerified'])), [('START', false), ('APPROVE', true)]);
    expect(find.text(_s['applicationAPPROVED']), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('review: rejection needs a reason and a list of corrections', (t) async {
    final backend = _Backend()..status = 'UNDER_REVIEW';
    await _pump(t, backend);
    await _tap(t, find.text('Master LLP'));
    await _tap(t, find.widgetWithText(OutlinedButton, _s['applicationReject']));
    final confirm = find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton));
    await _tap(t, confirm);
    expect(backend.decisions, isEmpty);
    expect(find.text(_s['applicationReasonRequired']), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, ' No licence ');
    await t.enterText(find.byType(TextFormField).last, 'Attach the licence\n\n Fix the address ');
    await _tap(t, confirm);
    expect(backend.decisions.single, {
      'action': 'REJECT',
      'submissionId': 's1',
      'authorityVerified': false,
      'reason': 'No licence',
      'corrections': ['Attach the licence', 'Fix the address'],
      'correctionStage': 'profile',
    });
  });
}
