import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_block_dialog.dart';
import 'beauty_kit.dart';

/// Clients blocked in Beauty (`/control/clients`). Figma V3.1 has no frame for it: the page follows «Операторы и
/// аудит» (127:248254), a note and the main action over a table. Beauty knows clients only by their account ID.
class BeautyBlockedClientsScreen extends StatefulWidget {
  const BeautyBlockedClientsScreen({super.key, required this.api});
  final BeautyControlApi api;

  @override
  State<BeautyBlockedClientsScreen> createState() => _BeautyBlockedClientsScreenState();
}

class _BeautyBlockedClientsScreenState extends State<BeautyBlockedClientsScreen> {
  static const _pageSize = 20;
  int _page = 0;
  int _version = 0;

  Future<void> _decide({String? unblock}) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showBeautyBlockDialog(context, widget.api, unblock: unblock);
    if (!mounted) return;
    if (done != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
    }
    // Also after giving up: a request that timed out may still have been applied.
    setState(() {
      _page = 0;
      _version++;
    });
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final note = Text(s['beautyBlockedNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted));
    final add = FilledButton.icon(
      key: const Key('beauty-block-new'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, 48))),
      onPressed: _decide,
      icon: const Icon(Icons.add),
      label: Text(s['beautyBlockClient']),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: LayoutBuilder(
            builder: (context, bounds) => bounds.maxWidth >= 700
                ? Row(children: [Expanded(child: note), const SizedBox(width: 16), add])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [note, const SizedBox(height: 12), add]),
          ),
        ),
        Expanded(
          child: BeautyLoad<BeautyPageOf<ControlClientBlock>>(
            version: (_version, _page),
            load: () => widget.api.blockedClients(page: _page, size: _pageSize),
            builder: (context, data, reload) => data.total == 0
                ? ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyBlockedEmpty'])
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    children: [_table(context, data.items), _pager(context, data)],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<ControlClientBlock> items) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return PTable(
      minWidth: 820,
      columns: [
        pFlex(s['beautyColClient'], 3),
        pFlex(s['beautyColReason'], 3),
        pFixed(s['beautyColSince'], 140),
        pFixed(s['beautyColBy'], 130),
        pFixed(s['beautyColAction'], 180),
      ],
      rows: [
        for (final b in items)
          () {
            final reason = b.reason == 'erased' ? s['beautyReasonErased'] : b.reason;
            final since = shortDate(s.lang, b.blockedAt);
            final action = TextButton(
              key: Key('beauty-unblock-${b.subject}'),
              style: const ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
                alignment: Alignment.centerLeft,
              ),
              onPressed: () => _decide(unblock: b.subject),
              child: Text(s['beautyUnblock']),
            );
            return (
              key: Key('beauty-blocked-${b.subject}'),
              onTap: null,
              selected: false,
              cells: <Widget>[Text(b.subject), Text(reason), Text(since), Text(maskedId(b.blockedBy)), action],
              narrow: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.subject, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(reason),
                  Text('${s['beautyColSince']}: $since · ${s['beautyColBy']}: ${maskedId(b.blockedBy)}', style: muted),
                  action,
                ],
              ),
            );
          }(),
      ],
    );
  }

  Widget _pager(BuildContext context, BeautyPageOf<ControlClientBlock> data) {
    final s = Strings.of(context);
    final from = _page * _pageSize + 1;
    return Row(
      children: [
        Expanded(
          child: Text(
            '$from–${from + data.items.length - 1} ${s['beautyOf']} ${data.total}',
            key: const Key('beauty-range'),
            style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
          ),
        ),
        IconButton(
          key: const Key('beauty-prev'),
          tooltip: s['beautyPrev'],
          icon: const Icon(Icons.chevron_left),
          onPressed: _page == 0 ? null : () => setState(() => _page--),
        ),
        IconButton(
          key: const Key('beauty-next'),
          tooltip: s['beautyNext'],
          icon: const Icon(Icons.chevron_right),
          onPressed: data.hasNext ? () => setState(() => _page++) : null,
        ),
      ],
    );
  }
}
