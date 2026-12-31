import 'ops_http.dart';
import 'rule_fields.dart';

export 'rule_fields.dart';

typedef Automation = ({String id, String name, bool enabled, int? publishedVersion, int? draftVersion, DateTime? updatedAt});
typedef AutomationList = ({bool emergencyStop, List<Automation> items});
typedef AutomationVersion = ({int version, String state, Map<String, dynamic> definition, DateTime? publishedAt});
typedef AutomationDetail = ({Automation automation, List<AutomationVersion> versions, List<AutomationRunEntry> runs});
typedef AutomationRunEntry = ({int version, Map<String, int> result, DateTime? at});
typedef DryRun = ({int? matched, int? alreadyEnrolled, int? pushConsented, bool belowMinimum, int minimumCohort, String actionType});
typedef DeadLetter = ({String jobId, String automationId, int version, String subjectType, int attempts, String reason, DateTime? updatedAt});
typedef FollowupTask = ({String id, String subjectType, String subjectId, String title, String status, DateTime? createdAt});

/// A trigger of the catalog; an unavailable one carries the server's reason and cannot be chosen.
typedef Trigger = ({
  String code,
  String subjectType,
  String description,
  bool available,
  String? unavailableReason,
  String actionType,
});

/// The definition of a scenario as the server validates it. [conditions] may be empty.
typedef AutomationDefinition = ({
  String trigger,
  int? inactiveDays,
  int? maxAgeDays,
  List<RuleCondition> conditions,
  int delayMinutes,
  String actionType,
  String? campaignId,
  String? taskTitle,
});

Map<String, Object?> definitionBody(AutomationDefinition d) => {
  'trigger': d.trigger,
  'inactiveDays': ?d.inactiveDays,
  'maxAgeDays': ?d.maxAgeDays,
  'conditions': ruleBody(d.conditions),
  'delayMinutes': d.delayMinutes,
  'action': {
    'type': d.actionType,
    'campaignId': ?d.campaignId,
    'taskTitle': ?d.taskTitle,
  },
};

DryRun _preview(Map<String, dynamic> d) => (
  matched: opsIntOrNull(d['matched']),
  alreadyEnrolled: opsIntOrNull(d['alreadyEnrolled']),
  pushConsented: opsIntOrNull(d['pushConsented']),
  belowMinimum: (d['belowMinimum'] as bool?) ?? false,
  minimumCohort: opsInt(d['minimumCohort']),
  actionType: (d['actionType'] as String?) ?? '',
);

Automation _automation(Map<String, dynamic> r) => (
  id: r['id'] as String,
  name: r['name'] as String,
  enabled: r['enabled'] as bool,
  publishedVersion: opsIntOrNull(r['publishedVersion']),
  draftVersion: opsIntOrNull(r['draftVersion']),
  updatedAt: opsTime(r['updatedAt']),
);

/// Automation scenarios, their queue and follow-up tasks (docs/marketing/AUTOMATION.md).
class AutomationApi {
  AutomationApi(this._http);
  final OpsHttp _http;

  Future<AutomationList> list() async {
    final d = await _http.object('GET', '/automations');
    return (emergencyStop: d['emergencyStop'] as bool, items: [for (final r in opsRows(d['items'])) _automation(r)]);
  }

  Future<AutomationDetail> detail(String id) async {
    final d = await _http.object('GET', '/automations/$id');
    return (
      automation: _automation(d['automation'] as Map<String, dynamic>),
      versions: [
        for (final v in opsRows(d['versions']))
          (
            version: opsInt(v['version']),
            state: v['state'] as String,
            definition: v['definition'] as Map<String, dynamic>,
            publishedAt: opsTime(v['publishedAt']),
          ),
      ],
      runs: [
        for (final r in await _http.list('/automations/$id/runs'))
          (
            version: opsInt(r['version']),
            result: (r['result'] as Map<String, dynamic>).map((k, v) => MapEntry(k, opsInt(v))),
            at: opsTime(r['at']),
          ),
      ],
    );
  }

  Future<DryRun> dryRun(String id) async =>
      _preview(await _http.object('POST', '/automations/$id/dry-run'));

  /// Counts for an unsaved definition.
  Future<DryRun> preview(AutomationDefinition d) async => _preview(
    await _http.object(
      'POST',
      '/automations/preview',
      body: {'definition': definitionBody(d)},
    ),
  );

  Future<List<Trigger>> triggers() async => [
    for (final t in await _http.list('/automations/triggers'))
      (
        code: t['trigger'] as String,
        subjectType: t['subjectType'] as String,
        description: (t['description'] as String?) ?? '',
        available: t['available'] as bool,
        unavailableReason: t['unavailableReason'] as String?,
        actionType: t['actionType'] as String,
      ),
  ];

  Future<void> create(String name, AutomationDefinition d) => _http.call(
    'POST',
    '/automations',
    body: {'name': name, 'definition': definitionBody(d)},
  );

  Future<void> saveDraft(String id, AutomationDefinition d) => _http.call(
    'PUT',
    '/automations/$id/draft',
    body: {'definition': definitionBody(d)},
  );

  Future<void> publish(String id) => _http.call('POST', '/automations/$id/publish');
  Future<void> enable(String id) => _http.call('POST', '/automations/$id/enable');
  Future<void> disable(String id) => _http.call('POST', '/automations/$id/disable');
  Future<void> stopAll() => _http.call('POST', '/automations/stop-all');
  Future<void> resumeAll() => _http.call('POST', '/automations/resume-all');

  Future<List<DeadLetter>> deadLetters() async => [
    for (final r in await _http.list('/automations/dead-letters'))
      (
        jobId: r['jobId'] as String,
        automationId: r['automationId'] as String,
        version: opsInt(r['version']),
        subjectType: r['subjectType'] as String,
        attempts: opsInt(r['attempts']),
        reason: (r['reason'] as String?) ?? '',
        updatedAt: opsTime(r['updatedAt']),
      ),
  ];

  Future<void> requeue(String jobId) => _http.call('POST', '/automations/dead-letters/$jobId/requeue');

  Future<List<FollowupTask>> tasks(String status) async => [
    for (final r in await _http.list('/automations/tasks', query: {'status': status}))
      (
        id: r['id'] as String,
        subjectType: r['subjectType'] as String,
        subjectId: r['subjectId'] as String,
        title: r['title'] as String,
        status: r['status'] as String,
        createdAt: opsTime(r['createdAt']),
      ),
  ];

  Future<void> closeTask(String id, String status) => _http.call('POST', '/automations/tasks/$id/close', body: {'status': status});
}
