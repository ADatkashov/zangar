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
});

/// Server limit of a task brief.
const agentBriefLimit = 2000;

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
);

/// `/ai/agents` and `/ai/agent-tasks`. The API has no task list: a task is read back by its id.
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
}
