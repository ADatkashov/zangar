import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import 'admin_parts.dart';

/// Who changed a setting, a catalogue item or a moderation decision, and when. Filtered by person and object.
class ConfigurationLogView extends StatefulWidget {
  const ConfigurationLogView({super.key, required this.api, required this.mode});
  final AdminApi api;

  /// The switch back to the access history, shown above the filters.
  final Widget mode;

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

  Widget _filters(AdminStrings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      widget.mode,
      Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.md),
        child: Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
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
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return PagedView<ConfigurationEntry>(
      key: ValueKey(_applied),
      fetch: (offset, limit) =>
          widget.api.configurationLog(actor: _applied.actor, resourceId: _applied.resource, limit: limit, offset: offset),
      emptyText: s['adAuditEmpty'],
      header: _filters(s),
      itemBuilder: (context, e) => ZCard(
        key: Key('change-${e.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Action codes are written by many server modules; they are shown as recorded.
            Text(e.action, style: t.titleSmall),
            Text(formatWhen(s.lang, e.createdAt.toLocal()), style: t.bodySmall?.copyWith(color: muted)),
            const SizedBox(height: ZSpace.xs),
            Text('${s['adColActor']}: ${shortId(e.actorSubject)}', style: t.bodySmall),
            Text('${s['adColTarget']}: ${shortId(e.resourceId)}', style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
