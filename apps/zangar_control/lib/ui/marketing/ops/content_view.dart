import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../../orders_pager.dart';
import '../marketing_format.dart';
import 'content_detail_screen.dart';
import 'content_editor.dart';
import 'content_filters.dart';
import 'content_labels.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The internal content library: filtered, paged list. Creating needs `MARKETING_WRITE`.
class ContentView extends StatefulWidget {
  const ContentView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<ContentView> createState() => _ContentViewState();
}

class _ContentViewState extends State<ContentView> {
  ContentFilter _filter = noContentFilter;
  int _page = 0;
  int _size = 25;
  int _revision = 0;

  Future<void> _create() async {
    if (await openContentEditor(context, widget.ops.content, widget.ops.center, widget.ops.options) && mounted) setState(() => _revision++);
  }

  Future<void> _open(String id, VoidCallback reload) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ContentDetailScreen(ops: widget.ops, id: id)));
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return ListView(key: const Key('content-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      OpsNote(l['mct.note']),
      if (AccessScope.can(context, Perm.marketingWrite))
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(key: const Key('content-create'), style: inlineButton, onPressed: _create, icon: const Icon(Icons.add), label: Text(l['mct.create'])),
        )
      else
        OpsNote(l['mct.readOnly']),
      const SizedBox(height: ZSpace.sm),
      ContentFilters(
        center: widget.ops.center,
        options: widget.ops.options,
        value: _filter,
        onChanged: (f) => setState(() {
          _filter = f;
          _page = 0;
        }),
      ),
      const SizedBox(height: ZSpace.sm),
      OpsLoad<({int total, List<ContentItem> items})>(
        key: ValueKey('$_filter|$_page|$_size|$_revision'),
        prefix: 'content',
        compact: true,
        load: () => widget.ops.content.page(_filter, offset: _page * _size, limit: _size),
        builder: (context, d, reload) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (d.items.isEmpty) OpsEmpty(key: const Key('content-empty'), title: l['mct.empty']) else _table(context, d.items, reload),
          OrdersPager(
            total: d.total,
            page: _page,
            size: _size,
            onPage: (n) => setState(() => _page = n),
            onSize: (n) => setState(() {
              _size = n;
              _page = 0;
            }),
          ),
        ]),
      ),
    ]);
  }

  Widget _table(BuildContext context, List<ContentItem> items, VoidCallback reload) {
    final l = Loc.of(context);
    return OpsTable(
      columns: [
        (title: l['mct.name'], flex: 30),
        (title: l['mct.type'], flex: 18),
        (title: l['mo.status'], flex: 18),
        (title: l['mct.languages'], flex: 12),
        (title: l['mct.calendarDate'], flex: 14),
        (title: l['mct.updated'], flex: 16),
      ],
      rows: [
        for (final c in items)
          (
            key: 'content-${c.id}',
            cells: [
              Text(c.name, style: Theme.of(context).textTheme.titleSmall),
              Text(codeLabel(l, 'mct.type', c.type)),
              ZStatusBadge(kind: contentStatusKind(c.status), label: codeLabel(l, 'mct.status', c.status)),
              Text(c.variants.keys.map((k) => k.toUpperCase()).join(' ')),
              Text(c.scheduledOn == null ? '—' : shortDate(DateTime.parse(c.scheduledOn!))),
              Text(c.updatedAt == null ? '—' : dateTime(c.updatedAt!)),
            ],
            action: null,
            onTap: () => _open(c.id, reload),
          ),
      ],
    );
  }
}
