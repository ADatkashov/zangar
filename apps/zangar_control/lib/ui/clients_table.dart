import 'package:material_ui/material_ui.dart';

import '../catalog/catalog_api.dart';
import 'localization/admin_strings.dart';
import 'localization/people_loc.dart';
import 'people_table.dart';
import 'people_v31.dart';
import 'strings.dart';

/// The clients table of frame 127:246337.
class ClientTable extends StatelessWidget {
  const ClientTable({
    super.key,
    required this.rows,
    required this.selected,
    required this.onTap,
    required this.blocked,
    required this.active,
  });
  final List<ClientRow> rows;
  final String? selected;
  final VoidCallback? Function(ClientRow) onTap;
  final bool Function(ClientRow) blocked;
  final bool Function(ClientRow) active;

  Widget _tag(BuildContext context, ClientRow c) => blocked(c)
      ? PTag(tone: PTone.danger, label: AdminStrings.of(context)['cdBlockedBadge'])
      : active(c)
      ? PTag(tone: PTone.success, label: Strings.of(context)['cliStActive'])
      : PTag(tone: PTone.neutral, label: Strings.of(context)['cliStInactive']);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String name(ClientRow c) => (c.displayName ?? '').trim().isEmpty ? s['clientNoName'] : c.displayName!.trim();
    return PTable(
      minWidth: 620,
      columns: [
        pFlex(s['cliThClient']),
        pFixed(s['cliThOrders'], 90),
        pFixed(s['cliThFirst'], 130),
        pFixed(PeopleStrings.of(context)['colLast'], 120),
        pFixed(s['cliThStatus'], 151),
      ],
      rows: [
        for (final c in rows)
          (
            key: Key('client-${c.subject}'),
            onTap: onTap(c),
            selected: c.subject == selected,
            cells: [
              PTitleCell(title: Text(name(c)), caption: 'ID ${maskedId(c.subject)}'),
              Text('${c.orders}'),
              Text(shortDate(s.lang, c.firstOrderAt)),
              Text(shortDate(s.lang, c.lastOrderAt)),
              _tag(context, c),
            ],
            narrow: PNarrowRow(
              title: Text(name(c)),
              lines: [
                [
                  '${c.orders} ${s['cliOrdersUnit']}',
                  if (c.lastOrderAt != null) '${s['clientLast']}: ${shortDate(s.lang, c.lastOrderAt)}',
                ].join(' · '),
              ],
              trailing: _tag(context, c),
            ),
          ),
      ],
    );
  }
}
