import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/content_api.dart';
import '../../localization/loc.dart';
import '../../orders_pager.dart';
import '../marketing_format.dart';
import 'content_text_card.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Append-only status history and saved versions of one item, newest first.
class ContentLogScreen extends StatefulWidget {
  const ContentLogScreen({super.key, required this.api, required this.id, required this.name});
  final ContentApi api;
  final String id;
  final String name;

  @override
  State<ContentLogScreen> createState() => _ContentLogScreenState();
}

class _ContentLogScreenState extends State<ContentLogScreen> {
  String _part = 'history';
  int _page = 0;
  int _size = 25;

  Widget _pager(int total) => OrdersPager(
    total: total,
    page: _page,
    size: _size,
    onPage: (n) => setState(() => _page = n),
    onSize: (n) => setState(() {
      _size = n;
      _page = 0;
    }),
  );

  Widget _history() => OpsLoad<({int total, List<ContentEvent> items})>(
    key: ValueKey('history|$_page|$_size'),
    prefix: 'content-history',
    load: () => widget.api.history(widget.id, offset: _page * _size, limit: _size),
    builder: (context, d, _) {
      final l = Loc.of(context);
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        if (d.items.isEmpty) OpsEmpty(title: l['mct.noHistory']),
        for (final e in d.items)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${codeLabel(l, 'mct.action', e.action)} · ${codeLabel(l, 'mct.status', e.toStatus)}', style: Theme.of(context).textTheme.titleSmall),
                Text([if (e.at != null) dateTime(e.at!), '${l['mct.version']} ${e.version}', e.actor].join(' · '), style: Theme.of(context).textTheme.bodySmall),
                if (e.note case final note?) Text(note),
              ]),
            ),
          ),
        _pager(d.total),
      ]);
    },
  );

  Widget _versions() => OpsLoad<({int total, List<ContentVersion> items})>(
    key: ValueKey('versions|$_page|$_size'),
    prefix: 'content-versions',
    load: () => widget.api.versions(widget.id, offset: _page * _size, limit: _size),
    builder: (context, d, _) {
      final l = Loc.of(context);
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        for (final v in d.items)
          ExpansionTile(
            key: Key('content-version-${v.version}'),
            title: Text('${l['mct.version']} ${v.version} · ${v.name}'),
            subtitle: Text([if (v.createdAt != null) dateTime(v.createdAt!), v.author].join(' · ')),
            children: [ContentTexts(variants: v.variants, keyPrefix: 'content-v${v.version}')],
          ),
        _pager(d.total),
      ]);
    },
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsPage(
      title: widget.name,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: OpsChips(
            prefix: 'content-log',
            values: {'history': l['mct.history'], 'versions': l['mct.versions']},
            selected: _part,
            onSelected: (v) => setState(() {
              _part = v;
              _page = 0;
            }),
          ),
        ),
        Expanded(child: _part == 'history' ? _history() : _versions()),
      ]),
    );
  }
}
