import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import '../settings/v31_parts.dart';
import 'admin_parts.dart' show inlineButton;

/// The other recorded Control actions (settings, catalogue, moderation, exports): who, what and when.
class ConfigurationLogView extends StatefulWidget {
  const ConfigurationLogView({super.key, required this.api});
  final AdminApi api;

  @override
  State<ConfigurationLogView> createState() => _ConfigurationLogViewState();
}

class _ConfigurationLogViewState extends State<ConfigurationLogView> {
  ({String actor, String resource}) _applied = (actor: '', resource: '');
  final _actor = TextEditingController();
  final _resource = TextEditingController();

  @override
  void dispose() {
    _actor.dispose();
    _resource.dispose();
    super.dispose();
  }

  Widget _field(String id, String label, TextEditingController controller) => SizedBox(
    width: 220,
    child: TextField(
      key: Key('changes-filter-$id'),
      controller: controller,
      maxLength: 128,
      decoration: InputDecoration(labelText: label, isDense: true, counterText: ''),
    ),
  );

  Widget _filters(AdminStrings s) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _field('actor', s['adFilterActor'], _actor),
        _field('resource', s['adFilterTarget'], _resource),
        FilledButton(
          key: const Key('changes-apply'),
          style: inlineButton,
          onPressed: () => setState(() => _applied = (actor: _actor.text.trim(), resource: _resource.text.trim())),
          child: Text(s['adApply']),
        ),
      ],
    ),
  );

  // Action codes are written by many server modules; they are shown as recorded. Full values can be selected and
  // pasted into the exact-match filters.
  Widget _card(BuildContext context, AdminStrings s, ConfigurationEntry e) {
    final z = ZV31.of(context);
    return V31Pane(
      key: Key('change-${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e.action, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          Text(formatWhen(s.lang, e.createdAt.toLocal()), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: ZSpace.xs),
          SelectableText('${s['adColActor']}: ${e.actorSubject}', style: ZV31Text.caption.copyWith(color: z.ink)),
          SelectableText('${s['adColTarget']}: ${e.resourceId}', style: ZV31Text.caption.copyWith(color: z.ink)),
        ],
      ),
    );
  }

  Widget _table(AdminStrings s, List<ConfigurationEntry> items) => V31Table(
    columns: [(s['adColWhen'], 18), (s['adColActor'], 30), (s['adColAction'], 28), (s['adColTarget'], 24)],
    rows: [
      for (final e in items)
        (
          key: Key('change-${e.id}'),
          selected: false,
          onTap: null,
          cells: [
            Text(formatWhen(s.lang, e.createdAt.toLocal())),
            SelectableText(e.actorSubject),
            Text(e.action),
            SelectableText(e.resourceId),
          ],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => v31Scope((context) {
    final s = AdminStrings.of(context);
    return PagedView<ConfigurationEntry>(
      key: ValueKey(_applied),
      fetch: (offset, limit) =>
          widget.api.configurationLog(actor: _applied.actor, resourceId: _applied.resource, limit: limit, offset: offset),
      emptyText: s['adAuditEmpty'],
      header: _filters(s),
      itemBuilder: (context, e) => _card(context, s, e),
      bodyBuilder: (context, items) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 600
            ? _table(s, items)
            : Column(
                children: [
                  for (final e in items)
                    Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: _card(context, s, e)),
                ],
              ),
      ),
    );
  });
}
