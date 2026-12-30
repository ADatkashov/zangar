import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import '../form_page.dart';
import '../paged_view.dart';
import 'trust_incident_create.dart';
import 'trust_incident_detail.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

class TrustIncidentsView extends StatefulWidget {
  const TrustIncidentsView({super.key, required this.api, required this.canManage, required this.assignees});
  final TrustApi api;
  final bool canManage;
  final Assignees assignees;

  @override
  State<TrustIncidentsView> createState() => _TrustIncidentsViewState();
}

class _TrustIncidentsViewState extends State<TrustIncidentsView> {
  String? _status, _severity, _category;
  int _version = 0;

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IncidentDetailPage(api: widget.api, id: id, canManage: widget.canManage, assignees: widget.assignees),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  Future<void> _create() async {
    await pushFormPage(
      context,
      IncidentForm(
        api: widget.api,
        onDone: () {
          if (mounted) setState(() => _version++);
        },
      ),
    );
  }

  Widget _drop(String id, String label, String? value, List<String> codes, ValueChanged<String?> set) {
    final s = TrustStrings.of(context);
    return FilterDrop(
      key: Key('incident-filter-$id'),
      label: label,
      allLabel: s['all'],
      value: value,
      width: 170,
      values: s.options(codes),
      onChanged: (v) => setState(() => set(v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _drop('status', s['status'], _status, incidentStatuses, (v) => _status = v),
              _drop('severity', s['priority'], _severity, incidentSeverities, (v) => _severity = v),
              _drop('category', s['category'], _category, incidentCategories, (v) => _category = v),
              if (widget.canManage)
                FilledButton.icon(
                  key: const Key('incident-new'),
                  style: inlineButton,
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: Text(s['incNew']),
                ),
            ],
          ),
        ),
        Expanded(
          child: PagedView<Incident>(
            key: ValueKey((_status, _severity, _category)),
            version: _version,
            fetch: (offset, limit) =>
                widget.api.incidents(status: _status, severity: _severity, category: _category, limit: limit, offset: offset),
            emptyText: s['incEmpty'],
            forbidden: trustForbidden(s),
            itemBuilder: (context, i) => _IncidentRow(incident: i, onTap: () => _open(i.id)),
          ),
        ),
      ],
    );
  }
}

class _IncidentRow extends StatelessWidget {
  const _IncidentRow({required this.incident, required this.onTap});
  final Incident incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final t = Theme.of(context).textTheme;
    final i = incident;
    return ZCard(
      key: Key('incident-${i.id}'),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.title, style: t.titleSmall),
                const SizedBox(height: ZSpace.xs),
                TrustBadges([severityBadge(s, i.severity), statusBadge(s, i.status)]),
                Text(
                  '${s[i.category]} · ${s['updated']}: ${trustWhen(s, i.updatedAt)}',
                  style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
