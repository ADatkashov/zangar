import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';

const _all = ['MARKETING_READ', 'MARKETING_WRITE', 'MARKETING_APPROVE'];

Future<void> _pump(WidgetTester t, OpsServer server, {List<String> perms = _all, Size size = const Size(1600, 2400), String lang = 'ru', double text = 1, ThemeData? theme}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final access = ControlAccess()..me = (subject: 'op', role: 'test', bootstrap: false, permissions: perms.toSet());
  await t.pumpWidget(AccessScope(
    access: access,
    child: MaterialApp(
      theme: theme ?? zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MarketingScreen(api: FakeBanners(), center: server.center()),
    ),
  ));
  await t.pumpAndSettle();
}

Finder _key(String k) => find.byKey(Key(k));

Future<void> _tap(WidgetTester t, String key) async {
  final f = _key(key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _enter(WidgetTester t, String key, String text) async {
  await t.ensureVisible(_key(key));
  await t.enterText(_key(key), text);
  await t.pumpAndSettle();
}

Future<void> _openTask(WidgetTester t) async {
  await _tap(t, 'mkt-tab-11');
  await _tap(t, 'agents-part-tasks');
  await t.scrollUntilVisible(_key(_task), 200, scrollable: find.descendant(of: _key('tasks-scroll'), matching: find.byType(Scrollable)).first);
  await _tap(t, _task);
}

const _task = 'task-00000000-0000-0000-0000-000000000001';

Future<void> _openItem(WidgetTester t) async {
  await _tap(t, 'mkt-tab-13');
  // The list is lazy: on a small screen the row is built only once scrolled to.
  await t.scrollUntilVisible(_key('content-n1'), 200, scrollable: find.descendant(of: _key('content-scroll'), matching: find.byType(Scrollable)).first);
  await _tap(t, 'content-n1');
}

void main() {
  testWidgets('no marketing read: no content tab', (t) async {
    await _pump(t, OpsServer(), perms: const []);
    expect(_key('mkt-tab-13'), findsNothing);
  });

  group('library list', () {
    testWidgets('server filters and paging go into the request', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-13');
      expect(_key('content-n1'), findsOneWidget);
      expect(find.textContaining('ничего не публикуется'), findsWidgets);
      await _tap(t, 'content-status-approved');
      await _tap(t, 'content-filters');
      await _tap(t, 'content-filter-city');
      await _tap(t, 'content-filter-city-option-test-city');
      expect(server.queries['GET /content'], {'status': 'approved', 'city': 'test-city', 'offset': '0', 'limit': '25'});
    });

    testWidgets('empty, forbidden and offline states', (t) async {
      final server = OpsServer()..empty = true;
      await _pump(t, server);
      await _tap(t, 'mkt-tab-13');
      expect(_key('content-empty'), findsOneWidget);
      server.fail['GET /content'] = (403, 'forbidden');
      await _tap(t, 'content-status-draft');
      expect(_key('content-forbidden'), findsOneWidget);
      server.fail.clear();
      server.offline = Exception('offline');
      await _tap(t, 'content-status-all');
      expect(_key('content-error'), findsOneWidget);
      expect(find.textContaining('Нет связи'), findsWidgets);
    });

    testWidgets('read-only operator sees texts and no actions', (t) async {
      await _pump(t, OpsServer(), perms: const ['MARKETING_READ']);
      await _tap(t, 'mkt-tab-13');
      expect(_key('content-create'), findsNothing);
      await _tap(t, 'content-n1');
      expect(_key('content-text-kk'), findsOneWidget);
      for (final k in ['submit', 'approve', 'reject', 'schedule', 'unschedule', 'edit', 'archive']) {
        expect(_key('content-$k'), findsNothing, reason: k);
      }
    });
  });

  group('editing', () {
    testWidgets('create needs a complete language, then posts the variants', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-13');
      await _tap(t, 'content-create');
      await _tap(t, 'ops-submit');
      expect(server.calls, isNot(contains('POST /content')));
      expect(find.text('Заполните хотя бы один язык'), findsWidgets);
      await _enter(t, 'content-name', 'Тест');
      await _enter(t, 'content-ru-title', 'Заголовок');
      await _enter(t, 'content-ru-body', 'Текст');
      await _enter(t, 'content-kk-title', 'Тақырып');
      await _tap(t, 'ops-submit');
      expect(find.text('Нужны и заголовок, и текст'), findsOneWidget);
      await _enter(t, 'content-kk-title', '');
      await _tap(t, 'content-cities');
      await _tap(t, 'content-cities-option-test-city');
      await _tap(t, 'content-cities-done');
      await _tap(t, 'ops-submit');
      expect(server.bodies['POST /content'], {
        'type': 'social_post',
        'name': 'Тест',
        'variants': {'ru': {'title': 'Заголовок', 'body': 'Текст'}},
        'cities': ['test-city'],
        'services': <Object>[],
      });
    });

    testWidgets('edit sends the version read', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _openItem(t);
      await _tap(t, 'content-edit');
      await _enter(t, 'content-name', 'Новое имя');
      await _tap(t, 'ops-submit');
      final body = server.bodies['PUT /content/n1']! as Map;
      expect(body['expectedVersion'], 2);
      expect(body['name'], 'Новое имя');
      expect(body['campaignId'], 'c2');
      expect((body['variants'] as Map).keys, ['ru', 'kk', 'en']);
    });
  });

  group('review and calendar', () {
    testWidgets('another author: approve with note, then schedule, unschedule, archive', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _openItem(t);
      await _tap(t, 'content-approve');
      await _enter(t, 'ops-reason', 'проверено');
      await _tap(t, 'ops-confirm');
      expect(server.bodies['POST /content/n1/approve'], {'version': 2, 'note': 'проверено'});
      await _tap(t, 'content-schedule');
      await t.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextButton)).last);
      await t.pumpAndSettle();
      expect((server.bodies['POST /content/n1/schedule']! as Map)['version'], 2);
      expect(find.textContaining('Дата в календаре'), findsOneWidget);
      await _tap(t, 'content-unschedule');
      expect(server.calls, contains('POST /content/n1/unschedule'));
      await _tap(t, 'content-archive');
      await _tap(t, 'ops-confirm');
      expect(server.calls, contains('POST /content/n1/archive'));
      expect(_key('content-edit'), findsNothing);
    });

    testWidgets('own item: approve is hidden, reject stays', (t) async {
      final server = OpsServer()..content = contentFixture(createdBy: 'op');
      await _pump(t, server);
      await _openItem(t);
      expect(_key('content-approve'), findsNothing);
      expect(find.textContaining('одобрить должен другой'), findsOneWidget);
      expect(_key('content-reject'), findsOneWidget);
    });

    testWidgets('server self-approval refusal is shown', (t) async {
      final server = OpsServer()..fail['POST /content/n1/approve'] = (403, 'self_approval');
      await _pump(t, server);
      await _openItem(t);
      await _tap(t, 'content-approve');
      await _tap(t, 'ops-confirm');
      expect(find.text('Автор не может одобрить свой материал'), findsOneWidget);
    });

    testWidgets('draft is submitted only when all three languages exist', (t) async {
      final server = OpsServer()..content = contentFixture(status: 'draft');
      await _pump(t, server);
      await _openItem(t);
      await _tap(t, 'content-submit');
      expect(server.bodies['POST /content/n1/submit'], {'version': 2});

      await t.pumpWidget(const SizedBox());
      final partial = OpsServer()..content = {...contentFixture(status: 'draft'), 'variants': {'ru': {'title': 'a', 'body': 'b'}}};
      await _pump(t, partial);
      await _openItem(t);
      expect(_key('content-submit'), findsNothing);
      expect(find.textContaining('заполните RU, KK и EN'), findsOneWidget);
    });

    testWidgets('history and versions', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _openItem(t);
      await _tap(t, 'content-log-open');
      expect(find.textContaining('тестовая пометка'), findsOneWidget);
      await _tap(t, 'content-log-versions');
      await _tap(t, 'content-version-2');
      expect(_key('content-v2-en'), findsOneWidget);
    });
  });

  group('agent tasks', () {
    testWidgets('approve a stored draft, turn it into content once, open it', (t) async {
      final server = OpsServer()..content = contentFixture(status: 'draft', createdBy: 'op');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agents-part-tasks');
      await _tap(t, 'task-00000000-0000-0000-0000-000000000001');
      expect(_key('task-convert'), findsNothing);
      await _tap(t, 'task-approve');
      await _tap(t, 'ops-confirm');
      expect(server.bodies['POST /ai/agent-tasks/00000000-0000-0000-0000-000000000001/approve'], isEmpty);
      expect(_key('task-approve'), findsNothing);
      await _tap(t, 'task-convert');
      await _enter(t, 'content-name', 'Из агента');
      await _enter(t, 'content-ru-title', 'Заголовок');
      await _tap(t, 'ops-submit');
      final body = server.bodies['POST /ai/agent-tasks/00000000-0000-0000-0000-000000000001/content']! as Map;
      expect(body['locale'], 'ru');
      expect(body['body'], 'Тестовый черновик от мока');
      expect(_key('task-convert'), findsNothing);
      await _tap(t, 'task-open-content');
      expect(_key('content-item-status'), findsOneWidget);
    });

    testWidgets('reject; without approve permission there is no review', (t) async {
      final server = OpsServer();
      await _pump(t, server, perms: const ['MARKETING_READ', 'MARKETING_WRITE']);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agents-part-tasks');
      await _tap(t, 'task-00000000-0000-0000-0000-000000000001');
      expect(_key('task-approve'), findsNothing);
      expect(_key('task-reject'), findsNothing);

      await t.pumpWidget(const SizedBox());
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agents-part-tasks');
      await _tap(t, 'task-review-PENDING');
      expect(server.queries['GET /ai/agent-tasks']!['reviewStatus'], 'PENDING');
      await _tap(t, 'task-00000000-0000-0000-0000-000000000001');
      await _tap(t, 'task-reject');
      await _tap(t, 'ops-confirm');
      expect(server.reviewStatus, 'REJECTED');
      expect(_key('task-convert'), findsNothing);
    });

    testWidgets('unknown task and empty list are explained', (t) async {
      final server = OpsServer()..fail['GET /ai/agent-tasks/00000000-0000-0000-0000-000000000001'] = (404, 'agent_task_not_found');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agents-part-tasks');
      await _tap(t, 'task-00000000-0000-0000-0000-000000000001');
      expect(_key('agent-task-error'), findsOneWidget);
      Navigator.of(t.element(_key('agent-task-error'))).pop();
      await t.pumpAndSettle();
      server.empty = true;
      await _tap(t, 'task-status-FAILED');
      expect(_key('tasks-empty'), findsOneWidget);
    });
  });

  testWidgets('phone, 200% text, three languages, dark: no overflow', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      await _pump(t, OpsServer(), size: const Size(360, 1200), lang: lang, text: 2, theme: zangarDarkTheme());
      await _openItem(t);
      await t.scrollUntilVisible(_key('content-edit'), 200, scrollable: find.descendant(of: _key('content-item-scroll'), matching: find.byType(Scrollable)).first);
      await _tap(t, 'content-edit');
      expect(t.takeException(), isNull, reason: lang);
      await t.pumpWidget(const SizedBox());
      await _pump(t, OpsServer(), size: const Size(360, 1200), lang: lang, text: 2, theme: zangarDarkTheme());
      await _openTask(t);
      expect(t.takeException(), isNull, reason: lang);
      await t.pumpWidget(const SizedBox());
    }
  });
}
