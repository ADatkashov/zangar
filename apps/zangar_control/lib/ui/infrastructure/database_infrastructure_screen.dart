import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart' show ControlApiException;
import '../../registry/shard_registry_api.dart';
import '../control_palette.dart';
import '../strings.dart';
import '../table/table_kit.dart';

/// Database Infrastructure: shards, city routes, migration history and audited changes of the platform shard registry.
/// Read only and only real data; there is no owner design reference, so it follows the Control list screens.
class DatabaseInfrastructureScreen extends StatefulWidget {
  const DatabaseInfrastructureScreen({super.key, required this.api});

  final ShardRegistryApi api;

  @override
  State<DatabaseInfrastructureScreen> createState() => _DatabaseInfrastructureScreenState();
}

/// One table section; [sub] lines are the muted second lines of the cells.
class _Cell {
  const _Cell(this.text, {this.sub, this.state});
  final String text;
  final String? sub;

  /// Server status code: the cell is drawn as a coloured status label.
  final String? state;
}

class _DatabaseInfrastructureScreenState extends State<DatabaseInfrastructureScreen> {
  /// Below this content width the six-column tables become cards.
  static const _tableWidth = 900.0;

  late Future<RegistryOverview> _overview;
  late Future<List<RegistryMigration>> _migrations;
  late Future<List<RegistryChange>> _changes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Errors are rendered by the builders; an early failure must not be reported as unhandled.
  void _load() {
    _overview = Future.sync(widget.api.overview)..ignore();
    _migrations = Future.sync(widget.api.migrations)..ignore();
    _changes = Future.sync(widget.api.changes)..ignore();
  }

  void _reload() => setState(_load);

  static String _when(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<RegistryOverview>(
      future: _overview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data;
        // Fail closed: nothing of an earlier answer is shown after a refusal or a failure.
        if (snapshot.hasError || data == null) return _unavailable(s, snapshot.error);
        return _content(context, s, data);
      },
    );
  }

  Widget _unavailable(Strings s, Object? error) {
    final api = error is ControlApiException ? error : null;
    final (key, icon, title, body) = switch (api) {
      ControlApiException(code: 'registry_not_configured') => (
        'dbi-not-configured',
        Icons.link_off,
        'dbiOffTitle',
        'dbiOffBody',
      ),
      ControlApiException(status: 403) => ('dbi-forbidden', Icons.lock_outline, 'dbiDeniedTitle', 'dbiDeniedBody'),
      _ => ('dbi-unavailable', Icons.cloud_off_outlined, 'dbiDownTitle', 'dbiDownBody'),
    };
    return ZStateView(
      key: Key(key),
      icon: icon,
      title: s[title],
      message: s[body],
      actionLabel: s['dbiRetry'],
      onAction: _reload,
    );
  }

  Widget _content(BuildContext context, Strings s, RegistryOverview data) {
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return LayoutBuilder(
      builder: (context, box) {
        final table = box.maxWidth >= _tableWidth && wideTable(context, box.maxWidth);
        return ListView(
          key: const Key('dbi-content'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['dbiTitle'], style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: ZSpace.xs),
                      Text(s['dbiSubtitle'], style: t.bodyMedium?.copyWith(color: muted)),
                      Text(
                        '${s['dbiVersion']}: ${data.version}',
                        key: const Key('dbi-version'),
                        style: t.bodyMedium?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('dbi-refresh'),
                  tooltip: s['dbiRefresh'],
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            _section(
              s,
              table: table,
              id: 'shards',
              title: 'dbiShards',
              empty: 'dbiNoShards',
              columns: const [('dbiShard', 3), ('dbiDomain', 2), ('dbiStatus', 2), ('dbiPool', 2)],
              rows: [
                for (final x in data.shards)
                  [_Cell(x.code), _Cell(x.domain), _Cell(x.state, state: x.state), _Cell('${x.poolMaxSize}')],
              ],
            ),
            _section(
              s,
              table: table,
              id: 'routes',
              title: 'dbiRoutes',
              empty: 'dbiNoRoutes',
              columns: const [
                ('dbiCity', 3),
                ('dbiDomain', 2),
                ('dbiLogical', 3),
                ('dbiStatus', 2),
                ('dbiRouteVersion', 1),
                ('dbiUpdated', 2),
              ],
              rows: [
                for (final x in data.routes)
                  [
                    _Cell(x.citySlug, sub: x.cityId),
                    _Cell(x.domain),
                    _Cell(x.logicalShard, sub: x.physicalShard),
                    _Cell(x.state, state: x.state),
                    _Cell('${x.routingVersion}'),
                    _Cell(_when(x.updatedAt)),
                  ],
              ],
            ),
            _later<RegistryMigration>(
              s,
              _migrations,
              'dbiMigrations',
              (items) => _section(
                s,
                table: table,
                id: 'migrations',
                title: 'dbiMigrations',
                note: 'dbiLatest',
                empty: 'dbiNoMigrations',
                columns: const [
                  ('dbiCity', 2),
                  ('dbiDomain', 2),
                  ('dbiFromTo', 3),
                  ('dbiStatus', 2),
                  ('dbiStarted', 2),
                  ('dbiFinished', 2),
                ],
                rows: [
                  for (final x in items)
                    [
                      _Cell(x.citySlug),
                      _Cell(x.domain),
                      _Cell('${x.sourceShard} → ${x.targetShard}'),
                      _Cell(x.status, state: x.status),
                      _Cell(_when(x.startedAt)),
                      _Cell(x.finishedAt == null ? '—' : _when(x.finishedAt!)),
                    ],
                ],
              ),
            ),
            _later<RegistryChange>(
              s,
              _changes,
              'dbiChanges',
              (items) => _section(
                s,
                table: table,
                id: 'changes',
                title: 'dbiChanges',
                note: 'dbiLatest',
                empty: 'dbiNoChanges',
                columns: const [('dbiWhen', 2), ('dbiObject', 4), ('dbiOperation', 2), ('dbiRole', 2)],
                rows: [
                  for (final x in items)
                    [
                      _Cell(_when(x.changedAt)),
                      _Cell(x.table, sub: x.entity.isEmpty ? null : x.entity),
                      _Cell(x.operation),
                      _Cell(x.changedBy),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// A section with its own request: its failure is stated in place and hides nothing else.
  Widget _later<T>(Strings s, Future<List<T>> future, String title, Widget Function(List<T>) build) =>
      FutureBuilder<List<T>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return _frame(s, title, child: const Center(child: CircularProgressIndicator()));
          }
          final data = snapshot.data;
          if (snapshot.hasError || data == null) {
            return _frame(s, title, child: Text(s['dbiSectionError'], key: Key('$title-error')));
          }
          return build(data);
        },
      );

  Widget _frame(Strings s, String title, {required Widget child, String? note}) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s[title], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (note != null) Text(s[note], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.sm),
          child,
        ],
      ),
    );
  }

  Widget _section(
    Strings s, {
    required bool table,
    required String id,
    required String title,
    required String empty,
    required List<(String, int)> columns,
    required List<List<_Cell>> rows,
    String? note,
  }) {
    final Widget body;
    if (rows.isEmpty) {
      body = ZCard(key: Key('dbi-$id-empty'), child: Text(s[empty]));
    } else if (table) {
      body = ZTable(
        key: Key('dbi-$id-table'),
        columns: [for (final (label, flex) in columns) ZColumn(s[label], flex)],
        rows: [
          for (final row in rows) ZRow(cells: [for (final c in row) _cell(s, c)]),
        ],
      );
    } else {
      final t = Theme.of(context).textTheme;
      final muted = ZangarColors.of(context).muted;
      body = Column(
        key: Key('dbi-$id-cards'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, c) in row.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Wrap(
                          spacing: ZSpace.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(s[columns[i].$1], style: t.bodySmall?.copyWith(color: muted)),
                            if (c.state != null) _status(s, c.state!) else Text(c.text, style: t.bodyMedium),
                            if (c.sub != null) Text(c.sub!, style: t.bodySmall?.copyWith(color: muted)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    return _frame(s, title, note: note, child: body);
  }

  Widget _cell(Strings s, _Cell c) => c.state != null ? _status(s, c.state!) : CellText(c.text, sub: c.sub);

  Widget _status(Strings s, String code) {
    final z = ZangarColors.of(context);
    final color = switch (code) {
      'ACTIVE' || 'SWITCHED' => controlGreen,
      'UNAVAILABLE' || 'DISABLED' || 'FAILED' => z.danger,
      'DRY_RUN' || 'ROLLED_BACK' => z.muted,
      _ => controlAmber,
    };
    final label = s['dbi.$code'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
      child: Text(
        // A status this build does not know is shown as the server sent it.
        label == 'dbi.$code' ? code : label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
