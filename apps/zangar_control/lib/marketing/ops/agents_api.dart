import 'content_api.dart';
import 'ops_http.dart';

typedef AgentAction = ({String code, String kind, bool requiresApproval});
typedef Agent = ({String id, String name, String role, int maxAutonomy, List<AgentAction> actions});

/// A task's output is text for a human: the server never applies it. [mock] means no real model answered.
typedef AgentTask = ({
  String id,
  String agent,
  String action,
  String status,
  String? output,
  bool mock,
  bool requiresApproval,
  bool injectionSuspected,
  String? failureCode,
  DateTime? createdAt,
  String requestedBy,
  String reviewStatus,
  String? reviewedBy,
  DateTime? reviewedAt,
  String? reviewNote,
  String? contentItemId,
});

/// Server limit of a task brief.
const agentBriefLimit = 2000;

const agentTaskStatuses = ['PENDING', 'SUCCEEDED', 'FAILED'];
const agentReviewStatuses = ['PENDING', 'APPROVED', 'REJECTED', 'NOT_REQUIRED'];

AgentTask _task(Map<String, dynamic> d) => (
  id: d['id'] as String,
  agent: d['agent'] as String,
  action: d['action'] as String,
  status: d['status'] as String,
  output: d['output'] as String?,
  mock: d['mock'] as bool,
  requiresApproval: d['requiresHumanApproval'] as bool,
  injectionSuspected: d['injectionSuspected'] as bool,
  failureCode: d['failureCode'] as String?,
  createdAt: opsTime(d['createdAt']),
  requestedBy: d['requestedBy'] as String,
  reviewStatus: d['reviewStatus'] as String? ?? 'NOT_REQUIRED',
  reviewedBy: d['reviewedBy'] as String?,
  reviewedAt: opsTime(d['reviewedAt']),
  reviewNote: d['reviewNote'] as String?,
  contentItemId: d['contentItemId'] as String?,
);

/// `/ai/agents` and `/ai/agent-tasks`. A review applies, publishes and sends nothing.
class AgentsApi {
  AgentsApi(this._http);
  final OpsHttp _http;

  Future<List<Agent>> agents() async => [
    for (final a in await _http.list('/ai/agents'))
      (
        id: a['id'] as String,
        name: a['name'] as String,
        role: a['role'] as String,
        maxAutonomy: opsInt(a['maxAutonomy']),
        actions: [
          for (final x in opsRows(a['actions'])) (code: x['code'] as String, kind: x['kind'] as String, requiresApproval: x['requiresApproval'] as bool),
        ],
      ),
  ];

  Future<AgentTask> submit(String agent, String action, String brief) async => _task(
    await _http.object('POST', '/ai/agents/${Uri.encodeComponent(agent)}/tasks', body: {'action': action, 'brief': brief}),
  );

  Future<AgentTask> task(String id) async => _task(await _http.object('GET', '/ai/agent-tasks/${Uri.encodeComponent(id)}'));

  Future<({int total, List<AgentTask> items})> tasks({String agent = '', String status = '', String reviewStatus = '', required int offset, required int limit}) async {
    final d = await _http.object('GET', '/ai/agent-tasks', query: {
      'agent': agent,
      'status': status,
      'reviewStatus': reviewStatus,
      'offset': '$offset',
      'limit': '$limit',
    });
    return (total: opsInt(d['total']), items: [for (final t in opsRows(d['items'])) _task(t)]);
  }

  Future<void> review(String id, {required bool approve, String note = ''}) => _http.call(
    'POST',
    '/ai/agent-tasks/${Uri.encodeComponent(id)}/${approve ? 'approve' : 'reject'}',
    body: {if (note.isNotEmpty) 'note': note},
  );

  /// Turns an approved draft into a library draft, once.
  Future<ContentItem> toContent(String id, String type, String language, ContentDraft d) async {
    final v = d.variants[language]!;
    return contentItemOf(
      await _http.object('POST', '/ai/agent-tasks/${Uri.encodeComponent(id)}/content', body: {
        'type': type,
        'locale': language,
        'name': d.name,
        'title': v.title,
        'body': v.body,
        'cities': d.cities,
        'services': d.services,
        'campaignId': ?d.campaignId,
      }),
    );
  }
}
