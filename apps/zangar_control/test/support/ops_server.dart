import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_control/marketing/marketing_center_api.dart';

/// In-memory stand-in for `/api/v1/control/marketing`. All data here is test data.
class OpsServer {
  /// `METHOD /path` (without the marketing prefix) of every request.
  final calls = <String>[];
  final bodies = <String, Object?>{};
  final queries = <String, Map<String, String>>{};

  /// Overrides: status and problem code per `METHOD /path`; an exception is thrown as a transport failure.
  final fail = <String, (int, String)>{};
  Object? offline;

  bool stopped = false;
  bool automationStopped = false;
  bool empty = false;

  /// The one library item and agent draft of the fake; tests change them.
  Map<String, Object?> content = contentFixture();
  String reviewStatus = 'PENDING';
  bool converted = false;

  /// The one campaign a test opens; tests change its state.
  Map<String, Object?> campaign = campaignFixture();

  HttpMarketingCenterApi center() => HttpMarketingCenterApi(baseUrl: 'https://test.invalid', send: send);

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final r = build() as http.Request;
    final path = r.url.path.replaceFirst('/api/v1/control/marketing', '');
    final key = '${r.method} $path';
    calls.add(key);
    queries[key] = r.url.queryParameters;
    if (r.body.isNotEmpty) bodies[key] = jsonDecode(r.body);
    if (offline != null) throw offline!;
    final error = fail[key];
    if (error != null) return http.Response(jsonEncode({'code': error.$2}), error.$1);
    return http.Response.bytes(utf8.encode(jsonEncode(_answer(key, path))), 200);
  }

  Object? _answer(String key, String path) {
    switch (key) {
      case 'POST /emergency-stop/engage':
        stopped = true;
        return _stop(paused: ['c2']);
      case 'POST /emergency-stop/release':
        stopped = false;
        return _stop();
      case 'GET /emergency-stop':
        return _stop();
      case 'POST /automations/stop-all':
        automationStopped = true;
      case 'GET /dashboard':
        return _dashboard;
    }
    if (path == '/audiences') {
      return empty ? const [] : [
        {'audience': 'CLIENT', 'people': 120, 'consented': 40, 'withDevice': 30, 'minCohort': 10},
        {'audience': 'PRO', 'people': 25, 'consented': null, 'withDevice': null, 'minCohort': 10},
        {'audience': 'BUSINESS', 'people': null, 'consented': null, 'withDevice': null, 'minCohort': 10},
      ];
    }
    if (path == '/segments') {
      return empty ? const [] : [{'id': 'seg-pro', 'name': 'Pro segment', 'active': true, 'audience': 'PRO'}];
    }
    if (path == '/segments/seg-pro/estimate') return {'size': 15, 'pushReachable': null, 'minCohort': 10};
    if (path == '/budgets') return empty ? _report(const [], const []) : _report(_lines, [_lines[1]]);
    if (path == '/spend') return empty ? const [] : _spend;
    if (path == '/budgets/journal') return empty ? const [] : _journal;
    if (path == '/calendar') return {'items': empty ? const [] : _calendar, 'truncated': false};
    if (path == '/api/v1/me/geo/cities') return const [{'slug': 'test-city', 'name': 'Тестовый город'}, {'slug': 'other-city', 'name': 'Другой город'}];
    if (path == '/api/v1/control/verticals') {
      return const {'items': [{'code': 'home_services', 'titleRu': 'Услуги для дома', 'titleKk': 'Үй қызметтері', 'titleEn': 'Home services'}]};
    }
    if (path == '/api/v1/categories') return const [{'id': 'cleaning', 'titleRu': 'Уборка', 'titleKk': 'Тазалау', 'titleEn': 'Cleaning'}];
    if (path == '/api/v1/services') return const [{'id': 'deep-cleaning', 'title': 'Генеральная уборка'}];
    if (path == '/campaigns/page') return _campaigns;
    if (key == 'GET /campaigns') return empty ? const [] : [_automationCampaign];
    if (key == 'GET /campaigns/c2') return campaign;
    if (key == 'GET /campaigns/c2/history') return const [{'action': 'create', 'toStatus': 'DRAFT', 'actor': 'op', 'at': '2026-12-20T10:00:00+05:00'}];
    if (path == '/segments/preview') return const {'size': 42, 'pushReachable': null, 'minCohort': 10};
    if (path == '/automations/triggers') return _triggers;
    if (path == '/automations/preview') return const {'matched': 25, 'alreadyEnrolled': null, 'pushConsented': 12, 'belowMinimum': true, 'minimumCohort': 10, 'actionType': 'push'};
    if (key == 'GET /deep-links') return {'domainConfigured': false, 'enabled': true, 'items': empty ? const [] : [_link]};
    if (path == '/content/export') return _export;
    if (path == '/content/n1/check') return const {'problems': [{'locale': 'ru', 'field': 'title', 'code': 'too_long', 'limit': 30, 'length': 41}]};
    if (key == 'GET /ai/settings') return _aiSettings;
    if (path == '/ai/usage') return const {'monthMicroUsd': 1500000, 'monthLimitMicroUsd': 20000000, 'requestsThisMonth': 7, 'mockRequestsThisMonth': 7};
    if (path == '/integrations') return const [{'key': 'meta_ads', 'kind': 'ads', 'configuration': 'not_configured', 'enabled': false, 'missingSettings': ['ZANGAR_META_ADS_ACCOUNT_ID']}];
    if (key == 'GET /flags') return const [{'key': 'marketing.deep_links', 'enabled': false, 'updatedAt': '2026-12-20T10:00:00+05:00'}];
    if (path.endsWith('/spend-gate') || path.endsWith('/spend-confirmation')) return _gate(path.endsWith('confirmation'));
    if (path == '/automations/dead-letters') return empty ? const [] : _dead;
    if (path == '/automations/tasks') return empty ? const [] : _tasks;
    if (path.startsWith('/automations') && path.endsWith('/dry-run')) return {'matched': null, 'alreadyEnrolled': null, 'pushConsented': null, 'belowMinimum': true, 'minimumCohort': 10, 'actionType': 'push'};
    if (path.endsWith('/runs')) return _runs;
    if (path.startsWith('/automations')) {
      if (path == '/automations' || path.endsWith('stop-all')) return {'emergencyStop': automationStopped, 'items': empty ? const [] : [_automation]};
      return {'automation': _automation, 'versions': _versions};
    }
    if (path == '/partner-leads/funnel') return _funnel;
    if (path == '/partner-leads/retention') {
      return {'unprocessedEnabled': true, 'unprocessedDays': 90, 'unprocessedAction': 'anonymise', 'dueNow': 1, 'anonymisedTotal': 2, 'deletedTotal': 0};
    }
    if (path == '/partner-leads') return {'total': empty ? 0 : 2, 'items': empty ? const [] : [_lead, _lead2]};
    if (path.startsWith('/partner-leads/')) return _detail;
    if (path == '/market/competitors') return empty ? const [] : _competitors;
    if (path == '/market/observations') return {'total': empty ? 0 : 3, 'items': empty ? const [] : _observations};
    if (path.startsWith('/analytics/')) return _analytics(path.substring('/analytics/'.length));
    if (path == '/ai/agents') return empty ? const [] : _agents;
    if (path.startsWith('/ai/agents/')) return _task(path.split('/')[3], (bodies[key]! as Map)['action'] as String);
    if (path == '/ai/agent-tasks') return {'total': empty ? 0 : 1, 'items': empty ? const [] : [_task('copywriter', 'copy_draft')]};
    if (path.startsWith('/ai/agent-tasks/')) {
      if (path.endsWith('/approve')) reviewStatus = 'APPROVED';
      if (path.endsWith('/reject')) reviewStatus = 'REJECTED';
      if (path.endsWith('/content')) {
        converted = true;
        return content;
      }
      return _task('copywriter', 'copy_draft');
    }
    if (path.startsWith('/content')) return _content(key, path);
    if (path == '/providers') return empty ? const [] : _providers;
    if (path == '/providers/meta/dry-run') return _adDryRun;
    if (path.endsWith('/dry-run') && path.startsWith('/providers/')) return _messageDryRun;
    return const <String, Object?>{};
  }

  Object? _content(String key, String path) {
    if (key == 'GET /content') return {'total': empty ? 0 : 1, 'items': empty ? const [] : [content]};
    if (path.endsWith('/versions')) {
      return {'total': 1, 'items': [{...content, 'author': content['createdBy']}]};
    }
    if (path.endsWith('/history')) {
      return {'total': 1, 'items': [{'action': 'submit', 'fromStatus': 'draft', 'toStatus': 'review_required', 'version': 2, 'note': 'тестовая пометка', 'actor': 'author', 'occurredAt': '2026-12-20T11:00:00+05:00'}]};
    }
    final next = {'submit': 'review_required', 'approve': 'approved', 'reject': 'rejected', 'schedule': 'scheduled', 'unschedule': 'approved', 'archive': 'archived'}[path.split('/').last];
    if (next != null) {
      content = {...content, 'status': next, 'scheduledOn': next == 'scheduled' ? (bodies[key]! as Map)['date'] : null};
    }
    return content;
  }

  Map<String, Object?> _analytics(String report) {
    final scope = {'from': '2026-11-20T00:00:00+05:00', 'to': '2026-12-20T00:00:00+05:00', 'city': null, 'minGroupSize': 5,
      'definitions': {if (report == 'funnels') 'client_orders': 'Orders created in the period', if (report == 'revenue') 'platformRevenue': 'Commission'}};
    switch (report) {
      case 'funnels':
        return {'scope': scope, 'funnels': empty ? const [] : _funnels, 'unavailable': [{'metric': 'app_open', 'reason': 'No app_open events'}]};
      case 'retention':
        return {'scope': scope, 'cohorts': empty ? const [] : _cohorts};
      case 'summary':
        return {
          'scope': scope,
          'repeat': {'customers': 40, 'repeatCustomers': 12, 'rateBps': 3000},
          'timeToFirstOrder': {'customers': null, 'medianHours': null},
          'activeCustomers': {'asOf': '2026-12-20', 'daily': null, 'weekly': 21, 'monthly': 64},
          'bannerCtrBps': null,
          'unavailable': [{'metric': 'ctr', 'reason': 'Too few'}, {'metric': 'cac', 'reason': 'No spend'}, {'metric': 'x_new', 'reason': 'Server reason'}],
        };
      case 'revenue':
        const money = {'orders': 40, 'ordersWithoutPrice': 6, 'valueTenge': 640000};
        return {
          'scope': scope,
          'statedServiceValue': money,
          'completedServiceValue': {'orders': null, 'ordersWithoutPrice': null, 'valueTenge': null},
          'confirmedPayments': {'mode': 'all', 'payments': 30, 'amountTenge': 480000, 'refundedTenge': 0},
          'confirmedPaymentsByMode': [{'mode': 'direct', 'payments': 30, 'amountTenge': 480000, 'refundedTenge': 0}],
          'platformRevenueTenge': 0,
        };
      default:
        return {'scope': scope, 'cities': empty ? const [] : _cities};
    }
  }

  Map<String, Object?> _task(String agent, String action) => {
    'id': '00000000-0000-0000-0000-000000000001',
    'agent': agent,
    'action': action,
    'status': 'SUCCEEDED',
    'output': 'Тестовый черновик от мока',
    'mock': true,
    'draft': true,
    'requiresHumanApproval': true,
    'injectionSuspected': false,
    'failureCode': null,
    'requestedBy': 'op',
    'createdAt': '2026-12-20T10:00:00+05:00',
    'reviewStatus': reviewStatus,
    'reviewedBy': reviewStatus == 'PENDING' ? null : 'op',
    'reviewedAt': reviewStatus == 'PENDING' ? null : '2026-12-20T12:00:00+05:00',
    'reviewNote': null,
    'contentItemId': converted ? content['id'] : null,
  };

  Map<String, Object?> _stop({List<String> paused = const []}) => {
    'engaged': stopped,
    'reason': stopped ? 'тестовая причина' : null,
    'changedBy': 'op',
    'changedAt': '2026-12-20T10:00:00+05:00',
    'pausedCampaigns': paused,
  };

  Map<String, Object?> _report(List<Object> lines, List<Object> alerts) => {
    'month': '2026-12',
    'currency': 'KZT',
    'emergencyStop': stopped,
    'adsPaidEnabled': false,
    'lines': lines,
    'alerts': alerts,
    'forecastUnavailableReason': lines.isEmpty ? 'No spend is recorded this month' : null,
  };

  Map<String, Object?> _gate(bool confirmed) => {
    'campaignId': 'c2',
    'paid': true,
    'allowed': false,
    'blockers': [
      {'code': 'paid_ads_disabled', 'message': 'Paid advertising is switched off'},
      if (!confirmed) {'code': 'spend_not_confirmed', 'message': 'The owner has not confirmed the spend of this campaign version'},
    ],
    'confirmation': confirmed ? {'id': 'k', 'campaignId': 'c2', 'amountTenge': 200000, 'confirmedAt': '2026-12-20T10:00:00+05:00'} : null,
  };
}

Map<String, Object?> campaignFixture({String channel = 'meta_ads', String status = 'DRAFT', String approval = 'approved'}) => {
  'id': 'c2',
  'name': 'Тестовая платная кампания',
  'objective': 'acquisition',
  'channel': channel,
  'status': status,
  'approvalStatus': approval,
  'services': ['home-services'],
  'cities': ['test-city'],
  'audience': {'recipients': 'CLIENT'},
  'creative': <String, Object?>{},
  'startsAt': '2027-01-10T00:00:00+05:00',
  'endsAt': '2027-01-21T00:00:00+05:00',
  'budgetTotalTenge': 200000,
  'budgetDailyTenge': 0,
  'createdBy': 'author',
};

Map<String, Object?> contentFixture({String status = 'review_required', String createdBy = 'author'}) => {
  'id': 'n1',
  'type': 'social_post',
  'status': status,
  'version': 2,
  'name': 'Тестовый пост',
  'variants': {
    'ru': {'title': 'Тестовый заголовок', 'body': 'Тестовый текст поста для проверки.', 'keywords': null},
    'kk': {'title': 'Сынақ тақырыбы', 'body': 'Тексеруге арналған сынақ мәтіні.', 'keywords': null},
    'en': {'title': 'Test title', 'body': 'Test post text for review.', 'keywords': null},
  },
  'cities': ['test-city'],
  'services': ['cleaning'],
  'campaignId': 'c2',
  'scheduledOn': status == 'scheduled' ? '2027-01-15' : null,
  'sourceTaskId': null,
  'createdBy': createdBy,
  'createdAt': '2026-12-20T10:00:00+05:00',
  'updatedAt': '2026-12-20T11:00:00+05:00',
  'submittedBy': status == 'draft' ? null : createdBy,
  'decidedBy': null,
  'decidedAt': null,
  'decisionNote': null,
  'externallyPublished': false,
};

const _lines = [
  {'scope': 'global', 'key': '', 'limitTenge': 500000, 'actualTenge': 210000, 'remainingTenge': 290000, 'usedPercent': 42, 'alert': null, 'forecastTenge': 310000},
  {'scope': 'channel', 'key': 'meta_ads', 'limitTenge': 200000, 'actualTenge': 170000, 'remainingTenge': 30000, 'usedPercent': 85, 'alert': 'warning', 'forecastTenge': 250000},
];
const _spend = [
  {'id': 1, 'spentOn': '2026-12-05', 'amountTenge': 170000, 'channel': 'meta_ads', 'city': 'test-city', 'service': 'beauty', 'source': 'manual', 'sourceNote': 'тестовый счёт 1', 'createdBy': 'op', 'createdAt': '2026-12-05T10:00:00+05:00'},
];
const _journal = [
  {'id': 1, 'action': 'budget_set', 'scope': 'global', 'key': '', 'month': '2026-12-01', 'oldAmountTenge': 0, 'newAmountTenge': 500000, 'note': 'тест', 'actor': 'op', 'at': '2026-12-01T09:00:00+05:00'},
];
final _calendar = [
  {'type': 'campaign', 'id': 'c1', 'title': 'Тестовая кампания', 'startsAt': '${_thisMonth}05T10:00:00+05:00', 'endsAt': null, 'status': 'ACTIVE', 'channel': 'push'},
  {'type': 'promo_code', 'id': 'p1', 'title': 'TEST10', 'startsAt': '${_thisMonth}05T00:00:00+05:00', 'endsAt': '${_thisMonth}20T00:00:00+05:00', 'status': 'active', 'channel': null},
  {'type': 'banner', 'id': 'b1', 'title': 'Тестовый баннер', 'startsAt': '${_thisMonth}12T00:00:00+05:00', 'endsAt': null, 'status': 'active', 'channel': null},
];
String get _thisMonth {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5));
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-';
}

const _campaigns = {
  'page': {
    'items': [
      {'id': 'c2', 'name': 'Тестовая платная кампания', 'objective': 'acquisition', 'channel': 'meta_ads', 'status': 'DRAFT', 'approvalStatus': 'approved', 'startsAt': null, 'endsAt': null, 'budgetTotalTenge': 200000, 'spentTenge': 0, 'views': 0, 'orders': 0},
    ],
    'total': 1,
    'counts': {'DRAFT': 1},
    'offset': 0,
    'limit': 10,
  },
  'totals': {'budgetTotalTenge': 200000, 'spentTenge': 0},
};
const _automation = {'id': 'a1', 'name': 'Тест: заказ без отзыва', 'enabled': false, 'publishedVersion': 1, 'draftVersion': 2, 'updatedAt': '2026-12-18T12:00:00+05:00'};
const _definition = {
  'trigger': 'order_without_review',
  'conditions': {'all': [{'field': 'orders_completed', 'op': 'gte', 'value': 2}]},
  'delayMinutes': 60,
  'action': {'type': 'push', 'campaignId': 'c1'},
};
const _versions = [
  {'version': 1, 'state': 'published', 'definition': _definition, 'createdBy': 'op', 'createdAt': '2026-12-01T09:00:00+05:00', 'publishedAt': '2026-12-02T09:00:00+05:00'},
  {'version': 2, 'state': 'draft', 'definition': _definition, 'createdBy': 'op', 'createdAt': '2026-12-10T09:00:00+05:00', 'publishedAt': null},
];
const _runs = [
  {'id': 'r1', 'version': 1, 'actor': 'op', 'result': {'enrolled': 12, 'sent': 9, 'skipped': 3}, 'at': '2026-12-15T09:00:00+05:00'},
];
const _dead = [
  {'jobId': 'j1', 'automationId': 'a1', 'version': 1, 'subjectType': 'consumer', 'attempts': 5, 'reason': 'provider_refused', 'updatedAt': '2026-12-18T12:00:00+05:00'},
];
const _tasks = [
  {'id': 't1', 'automationId': 'a1', 'subjectType': 'partner', 'subjectId': 'partner-test-1', 'title': 'Помочь добавить услуги', 'status': 'open', 'createdAt': '2026-12-18T12:00:00+05:00', 'closedAt': null},
];
const _lead = {'id': 'l1', 'type': 'company', 'direction': 'home-services', 'city': 'test-city', 'source': 'website', 'stage': 'CONTACTED', 'organisationName': 'ТОО Тест', 'contactName': 'Тестовый Контакт', 'nextAction': 'перезвонить', 'nextActionDue': '2026-12-30', 'retentionUntil': '2027-12-01', 'erased': false, 'createdAt': '2026-12-01T09:00:00+05:00'};
const _lead2 = {'id': 'l2', 'type': 'beauty_salon', 'direction': 'beauty', 'city': 'test-city', 'source': 'referral', 'stage': 'NEW_LEAD', 'organisationName': 'Салон Тест', 'contactName': 'Пример', 'retentionUntil': '2027-12-01', 'erased': false, 'createdAt': '2026-12-02T09:00:00+05:00'};
const _detail = {
  'lead': {..._lead, 'contactPhone': '+7 000 000 00 00', 'contactEmail': 'test@example.invalid', 'consentNote': 'тестовая заявка'},
  'stageHistory': [
    {'fromStage': 'NEW_LEAD', 'toStage': 'CONTACTED', 'actor': 'op', 'occurredAt': '2026-12-03T09:00:00+05:00'},
  ],
  'contactHistory': [
    {'channel': 'phone', 'outcome': 'reached', 'actor': 'op', 'occurredAt': '2026-12-03T09:00:00+05:00'},
  ],
  'suggestion': {'differsFromManual': false, 'unavailableReason': 'not_linked'},
};
const _funnel = {
  'total': 4,
  'lost': 1,
  'stages': [
    {'stage': 'NEW_LEAD', 'current': 1, 'reached': 4},
    {'stage': 'CONTACTED', 'current': 2, 'reached': 3, 'conversionFromPrevious': 0.75},
  ],
  'lostByReason': {'no_response': 1},
  'bySource': [{'key': 'website', 'total': 3, 'lost': 1}],
  'byCity': [{'key': 'test-city', 'total': 4, 'lost': 1}],
};
const _competitors = [
  {'id': 'k1', 'name': 'Тестовый конкурент', 'direction': 'home-services', 'websiteUrl': 'https://example.invalid', 'note': 'тест', 'active': true},
];
const _observations = [
  {'id': 'o1', 'competitorName': 'Тестовый конкурент', 'category': 'tariff', 'kind': 'confirmed_fact', 'origin': 'manual', 'title': 'Тестовый тариф опубликован', 'body': 'Пример содержимого для теста.', 'sourceUrl': 'https://example.invalid/tariff', 'retrievedOn': '2026-12-10', 'archived': false},
  {'id': 'o2', 'category': 'strategy', 'kind': 'assumption', 'origin': 'ai', 'title': 'Тестовое предположение', 'body': 'Пример предположения для теста.', 'archived': false},
  {'id': 'o3', 'category': 'opportunity', 'kind': 'recommendation', 'origin': 'manual', 'title': 'Тестовая рекомендация', 'body': 'Пример рекомендации для теста.', 'archived': false},
];
const _dashboard = {
  'kpis': {
    'impressions': {'value': 0, 'previous': 0},
    'clicks': {'value': 0, 'previous': 0},
    'marketingOrders': {'value': 0, 'previous': 0},
    'promoUses': {'value': 0, 'previous': 0},
    'conversionBps': null,
    'previousConversionBps': null,
  },
  'series': <Object>[],
  'sources': <Object>[],
  'banners': <Object>[],
  'activities': <Object>[],
  'unavailable': <Object>[],
};

Map<String, Object?> _step(String key, int? records, [int? people]) => {'key': key, 'records': records, 'people': people};
final _funnels = [
  {'key': 'client_app', 'steps': <Object>[]},
  {'key': 'client_orders', 'steps': [_step('order_created', 40, 25), _step('order_confirmed', 30, 21), _step('order_completed', 18, 14), _step('order_paid', null, null)]},
  {'key': 'pro', 'steps': [_step('specialist_added', 9), _step('specialist_account_linked', 6)]},
];
const _cohorts = [
  {'month': '2026-10', 'size': 20, 'months': [{'offset': 1, 'customers': 8, 'rateBps': 4000}, {'offset': 2, 'customers': null, 'rateBps': null}]},
  {'month': '2026-11', 'size': null, 'months': <Object>[]},
];
const _cities = [
  {'city': 'test-city', 'activeOffers': 14, 'partners': 4, 'activeSpecialists': 9, 'orders': 40, 'completedOrders': 18, 'customers': 25, 'ordersPerSpecialistX100': 444},
  {'city': 'other-city', 'activeOffers': 2, 'partners': 1, 'activeSpecialists': 0, 'orders': null, 'completedOrders': null, 'customers': null, 'ordersPerSpecialistX100': null},
];
const _agents = [
  {'id': 'copywriter', 'name': 'Copywriter', 'role': 'Writes copy', 'maxAutonomy': 2, 'actions': [{'code': 'copy_draft', 'kind': 'DRAFT', 'requiresApproval': true}]},
  {'id': 'analyst', 'name': 'Analyst', 'role': 'Explains metrics', 'maxAutonomy': 1, 'actions': [{'code': 'metrics_summary', 'kind': 'ADVICE', 'requiresApproval': false}]},
];
const _providers = [
  {'key': 'meta', 'kind': 'ads', 'name': 'Meta Ads (test)', 'status': 'mock'},
  {'key': 'email', 'kind': 'message', 'name': 'Email (test)', 'status': 'mock'},
  {'key': 'push', 'kind': 'message', 'name': 'Push (test)', 'status': 'not_connected'},
];
const _adDryRun = {
  'provider': 'meta',
  'dryRun': true,
  'mock': true,
  'ad': {
    'gateAllowed': false,
    'blockers': [{'code': 'paid_ads_disabled', 'message': 'Paid advertising is switched off'}],
    'validationProblems': ['test problem'],
    'launchNote': 'Simulated only: nothing was created and no money was spent',
    'sample': {'mock': true, 'label': 'mock sample', 'impressions': 1000, 'clicks': 20, 'conversions': 2},
  },
  'message': null,
};
const _messageDryRun = {'provider': 'email', 'dryRun': true, 'mock': true, 'ad': null, 'message': {'wouldSend': true, 'blockers': <Object>[]}};

const _automationCampaign = {
  'id': 'c1', 'name': 'Тестовый пуш', 'objective': 'retention', 'channel': 'push', 'status': 'DRAFT', 'approvalStatus': 'approved',
  'audience': {'automation': true, 'recipients': 'CLIENT'},
};
const _triggers = [
  {'trigger': 'inactive_customer', 'subjectType': 'consumer', 'description': 'Test trigger description', 'available': true, 'actionType': 'push'},
  {'trigger': 'partner_without_services', 'subjectType': 'partner', 'description': 'Partner help', 'available': true, 'actionType': 'task'},
  {'trigger': 'abandoned_booking', 'subjectType': 'consumer', 'description': '', 'available': false, 'unavailableReason': 'No funnel events', 'actionType': 'push'},
];
const _link = {
  'link': {'code': 'test-link', 'target': 'home', 'vertical': 'home_services', 'utm': {'source': 'flyer', 'medium': 'qr'}, 'active': true},
  'path': '/l/test-link',
  'counts': {'opens': 17, 'installs': 3},
};
const _export = {
  'verticalEnabled': null,
  'items': [{'id': 'n1', 'name': 'Тестовый SEO', 'version': 2, 'texts': {'ru': {'title': 'Тестовый заголовок', 'summary': 'Коротко', 'description': 'Описание', 'keywords': 'тест'}}}],
  'skipped': [{'id': 'n2', 'name': 'Тестовый пропуск', 'problems': [{'locale': 'kk', 'field': 'variant', 'code': 'locale_missing'}]}],
};
const _aiSettings = {
  'autonomyLevel': 1, 'emergencyStop': false, 'externalOpsEnabled': false, 'autopilotEnabled': false,
  'monthlyLimitMicroUsd': 20000000, 'maxDailySpendTenge': 0, 'maxTotalSpendTenge': 0, 'updatedBy': 'owner', 'updatedAt': '2026-12-20T10:00:00+05:00',
};
