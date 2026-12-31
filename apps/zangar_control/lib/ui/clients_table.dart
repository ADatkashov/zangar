import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'localization/admin_strings.dart';
import 'localization/people_loc.dart';
import 'people_table.dart';
import 'people_v31.dart';
import 'strings.dart';

/// The name to show, or the "no name" wording.
String clientName(ClientRow c, Strings s) =>
    (c.displayName ?? '').trim().isEmpty ? s['clientNoName'] : c.displayName!.trim();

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
              PTitleCell(title: Text(clientName(c, s)), caption: 'ID ${maskedId(c.subject)}'),
              Text('${c.orders}'),
              Text(shortDate(s.lang, c.firstOrderAt)),
              Text(shortDate(s.lang, c.lastOrderAt)),
              _tag(context, c),
            ],
            narrow: PNarrowRow(
              title: Text(clientName(c, s)),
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

/// Range caption with previous and next, under the table.
class ClientPager extends StatelessWidget {
  const ClientPager({super.key, required this.range, required this.paged, this.onPrevious, this.onNext});
  final String range;
  final bool paged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget button(String key, String tooltip, ZV31Glyph glyph, VoidCallback? onPressed) => IconButton(
      key: Key(key),
      tooltip: tooltip,
      style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
      onPressed: onPressed,
      icon: ZV31Icon(glyph, size: 20),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(range, key: const Key('clients-shown'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
          if (paged) ...[
            button('clients-prev', s['applicationPrevious'], ZV31Glyph.arrowLeft, onPrevious),
            const SizedBox(width: 8),
            button('clients-next', s['applicationNext'], ZV31Glyph.chevronRight, onNext),
          ],
        ],
      ),
    );
  }
}
