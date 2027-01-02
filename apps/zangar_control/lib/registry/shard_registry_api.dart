import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart' show AuthorizedSend, HttpDisputesApi, controlJson;
import '../disputes/models.dart' show ControlApiException;
import '../net/control_timeouts.dart';

/// Read-only view of the platform shard registry (feature-flags service, ADR-024). The server answers without database
/// addresses or secret references; the console has no way to change anything.
class RegistryShard {
  const RegistryShard({required this.code, required this.domain, required this.state, required this.poolMaxSize});
  final String code, domain, state;
  final int poolMaxSize;
}

class RegistryRoute {
  const RegistryRoute({
    required this.domain,
    required this.cityId,
    required this.citySlug,
    required this.logicalShard,
    required this.physicalShard,
    required this.routingVersion,
    required this.state,
    required this.updatedAt,
  });
  final String domain, cityId, citySlug, logicalShard, physicalShard, state;
  final int routingVersion;
  final DateTime updatedAt;
}

class RegistryOverview {
  const RegistryOverview({required this.version, required this.shards, required this.routes});
  final int version;
  final List<RegistryShard> shards;
  final List<RegistryRoute> routes;
}

class RegistryMigration {
  const RegistryMigration({
    required this.id,
    required this.domain,
    required this.citySlug,
    required this.sourceShard,
    required this.targetShard,
    required this.status,
    required this.startedAt,
    this.finishedAt,
  });
  final String id, domain, citySlug, sourceShard, targetShard, status;
  final DateTime startedAt;
  final DateTime? finishedAt;
}

class RegistryChange {
  const RegistryChange({
    required this.id,
    required this.table,
    required this.operation,
    required this.entity,
    required this.changedBy,
    required this.changedAt,
  });
  final int id;
  final String table, operation, entity, changedBy;
  final DateTime changedAt;
}

abstract class ShardRegistryApi {
  Future<RegistryOverview> overview();
  Future<List<RegistryMigration>> migrations();
  Future<List<RegistryChange>> changes();
}

class HttpShardRegistryApi implements ShardRegistryApi {
  HttpShardRegistryApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  /// Web: the console origin (the BFF passes the call on when configured). Android: the registry service; empty when
  /// the build does not name one.
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  static const _path = '/api/v1/control/shard-registry';

  Future<Object?> _get(String path) {
    if (baseUrl.isEmpty) throw const ControlApiException(503, 'registry_not_configured');
    return controlJson(
      send,
      timeout,
      () => http.Request('GET', Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json',
    );
  }

  static List<Map<String, dynamic>> _rows(Object? body) => (body! as List).cast<Map<String, dynamic>>();

  static DateTime _at(Object? value) => HttpDisputesApi.wall(value! as String);

  @override
  Future<RegistryOverview> overview() async {
    final body = (await _get(_path))! as Map<String, dynamic>;
    return RegistryOverview(
      version: body['version'] as int,
      shards: [
        for (final j in _rows(body['shards']))
          RegistryShard(
            code: j['code'] as String,
            domain: j['domain'] as String,
            state: j['state'] as String,
            poolMaxSize: j['poolMaxSize'] as int,
          ),
      ],
      routes: [
        for (final j in _rows(body['routes']))
          RegistryRoute(
            domain: j['domain'] as String,
            cityId: j['cityId'] as String,
            citySlug: j['citySlug'] as String,
            logicalShard: j['logicalShard'] as String,
            physicalShard: j['physicalShard'] as String,
            routingVersion: j['routingVersion'] as int,
            state: j['state'] as String,
            updatedAt: _at(j['updatedAt']),
          ),
      ],
    );
  }

  @override
  Future<List<RegistryMigration>> migrations() async => [
    for (final j in _rows(await _get('$_path/migrations')))
      RegistryMigration(
        id: j['id'] as String,
        domain: j['domain'] as String,
        citySlug: j['citySlug'] as String,
        sourceShard: j['sourceShard'] as String,
        targetShard: j['targetShard'] as String,
        status: j['status'] as String,
        startedAt: _at(j['startedAt']),
        finishedAt: j['finishedAt'] == null ? null : _at(j['finishedAt']),
      ),
  ];

  @override
  Future<List<RegistryChange>> changes() async => [
    for (final j in _rows(await _get('$_path/changes')))
      RegistryChange(
        id: j['id'] as int,
        table: j['table'] as String,
        operation: j['operation'] as String,
        entity: j['entity'] as String? ?? '',
        changedBy: j['changedBy'] as String,
        changedAt: _at(j['changedAt']),
      ),
  ];
}
