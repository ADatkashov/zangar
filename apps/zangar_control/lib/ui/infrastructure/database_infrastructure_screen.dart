import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart' show ControlApiException;
import '../../registry/shard_registry_api.dart';
import '../localization/settings_v31_loc.dart';
import '../settings/v31_parts.dart';
import '../strings.dart';
import '../table/table_kit.dart' show wideTable;

/// Database Infrastructure: shards, city routes, migration history and audited changes of the platform shard registry.
/// Read only and only real data; there is no owner design reference, so it follows the Control list screens.
class DatabaseInfrastructureScreen extends StatelessWidget {
  const DatabaseInfrastructureScreen({super.key, required this.api, this.side});

  final ShardRegistryApi api;

  /// The platform flags card: on a wide screen V3.1 127:247516 puts it to the right of the registry. It stays when
  /// the registry itself is unavailable.
  final Widget? side;

  /// The narrowest content that takes the two columns.
  static const sideFrom = 1000.0;

  @override
  Widget build(BuildContext context) => v31Scope((context) {
    final registry = _Registry(api: api);
    final side = this.side;
    if (side == null) return registry;
    return Material(
      color: ZV31.of(context).bg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: registry),
          SizedBox(
            width: 360 + ZSpace.lg,
            child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(0, ZSpace.lg, ZSpace.lg, ZSpace.lg), child: side),
          ),
        ],
      ),
    );
  });
}

/// Below the V3.1 scope, so that every section can read the theme.
class _Registry extends StatefulWidget {
  const _Registry({required this.api});

  final ShardRegistryApi api;

  @override
  State<_Registry> createState() => _DatabaseInfrastructureScreenState();
}

/// One table section; [sub] lines are the muted second lines of the cells.
class _Cell {
  const _Cell(this.text, {this.sub, this.state});
  final String text;
  final String? sub;

  /// Server status code: the cell is drawn as a coloured status label.
  final String? state;
}

class _DatabaseInfrastructureScreenState extends State<_Registry> {
  /// Below these content widths a table becomes cards: the six-column one needs more room than the others.
  static const _tableWidth = 900.0;
  static const _shortTableWidth = 600.0;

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
  Widget build(BuildContext context) => Material(color: ZV31.of(context).bg, child: _view(context));

  Widget _view(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<RegistryOverview>(
      future: _overview,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ZV31Skeleton(label: s['dbiTitle'], hero: false);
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
    final (key, title, body) = switch (api) {
      ControlApiException(code: 'registry_not_configured') => ('dbi-not-configured', 'dbiOffTitle', 'dbiOffBody'),
      ControlApiException(status: 403) => ('dbi-forbidden', 'dbiDeniedTitle', 'dbiDeniedBody'),
      _ => ('dbi-unavailable', 'dbiDownTitle', 'dbiDownBody'),
    };
    return Center(
      child: SingleChildScrollView(
        child: Column(
          key: Key(key),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (api?.status == 403)
              ZV31State.noAccess(title: s[title], body: s[body])
            else
              ZV31State.error(title: s[title], body: s[body]),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _reload,
              child: Text(s['dbiRetry']),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Strings s, RegistryOverview data) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return LayoutBuilder(
      builder: (context, box) {
        final table = box.maxWidth >= _shortTableWidth && wideTable(context, box.maxWidth);
        final wide = box.maxWidth >= _tableWidth && table;
        return ListView(
          key: const Key('dbi-content'),
          padding: EdgeInsets.all(box.maxWidth < 600 ? ZSpace.md : ZSpace.lg),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['dbiTitle'], style: ZV31Text.title.copyWith(color: z.ink)),
                      const SizedBox(height: ZSpace.xs),
                      Text(s['dbiSubtitle'], style: muted),
                      Text(
                        '${s['dbiVersion']}: ${data.version}',
                        key: const Key('dbi-version'),
                        style: muted,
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
              columns: const [('dbiShard', 3), ('dbiDomain', 2), ('dbiPool', 2), ('dbiStatus', 2)],
              rows: [
                for (final x in data.shards)
                  [_Cell(x.code), _Cell(x.domain), _Cell('${x.poolMaxSize}'), _Cell(x.state, state: x.state)],
              ],
            ),
            _section(
              s,
              table: table,
              id: 'routes',
              title: 'dbiRoutes',
              empty: 'dbiNoRoutes',
              columns: const [('dbiCity', 3), ('dbiLogical', 3), ('dbiStatus', 2), ('dbiUpdated', 2)],
              rows: [
                for (final x in data.routes)
                  [
                    _Cell(x.citySlug, sub: x.cityId),
                    _Cell('${x.logicalShard} / ${x.physicalShard}', sub: x.domain),
                    _Cell(x.state, state: x.state),
                    _Cell(_when(x.updatedAt), sub: '${s['dbiRouteVersion']}: ${x.routingVersion}'),
                  ],
              ],
            ),
            _later<RegistryMigration>(
              s,
              _migrations,
              'dbiMigrations',
              (items) => _section(
                s,
                table: wide,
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
            return _frame(s, title, child: ZV31Skeleton(label: s[title], hero: false, rows: 2));
          }
          final data = snapshot.data;
          if (snapshot.hasError || data == null) {
            return _frame(s, title, child: Text(s['dbiSectionError'], key: Key('$title-error')));
          }
          return build(data);
        },
      );

  Widget _frame(Strings s, String title, {required Widget child, String? note}) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s[title], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          if (note != null) Text(s[note], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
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
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final Widget body;
    if (rows.isEmpty) {
      body = Text(id == 'migrations' ? SettingsV31Strings.of(context)['migrationsNone'] : s[empty],
          key: Key('dbi-$id-empty'), style: muted);
    } else if (table) {
      body = V31Table(
        key: Key('dbi-$id-table'),
        columns: [for (final (label, flex) in columns) (s[label], flex)],
        rows: [
          for (final row in rows)
            (key: null, selected: false, onTap: null, cells: [for (final c in row) _cell(s, c)]),
        ],
      );
    } else {
      body = Column(
        key: Key('dbi-$id-cards'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSpace.sm,
        children: [
          for (final row in rows)
            V31Pane(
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
                          Text(s[columns[i].$1], style: muted),
                          if (c.state != null)
                            _status(s, c.state!)
                          else
                            Text(c.text, style: ZV31Text.body.copyWith(color: z.ink)),
                          if (c.sub != null) Text(c.sub!, style: muted),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    }
    return _frame(s, title, note: note, child: body);
  }

  Widget _cell(Strings s, _Cell c) {
    if (c.state != null) return Align(alignment: Alignment.centerLeft, child: _status(s, c.state!));
    if (c.sub == null) return Text(c.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(c.text),
        Text(c.sub!, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      ],
    );
  }

  /// A status this build does not know is shown as the server sent it.
  Widget _status(Strings s, String code) {
    final label = s['dbi.$code'];
    return ZV31StatusTag(
      label == 'dbi.$code' ? code : label,
      tone: switch (code) {
        'ACTIVE' || 'SWITCHED' => ZV31Tone.success,
        'UNAVAILABLE' || 'FAILED' => ZV31Tone.danger,
        'DISABLED' || 'DRY_RUN' || 'ROLLED_BACK' => ZV31Tone.neutral,
        _ => ZV31Tone.warning,
      },
    );
  }
}
