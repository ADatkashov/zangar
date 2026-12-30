import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_access_models.dart';
import '../../security_trust/trust_api.dart';
import '../admins/admin_parts.dart';
import '../paged_view.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// Who may do what, as the server enforces it. Read only.
class TrustRolesView extends StatelessWidget {
  const TrustRolesView({super.key, required this.api});
  final TrustApi api;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustLoader<List<RoleGrant>>(
      load: api.roles,
      builder: (context, roles, _) => ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['rolesNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.sm),
          for (final r in roles)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('role-${r.role}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['role.${r.role}'], style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: ZSpace.xs),
                    for (final p in r.permissions) Text(s['perm.$p'], style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const deletionStatuses = ['pending', 'cancelled', 'completed'];

/// Account deletions people asked for. Nothing here carries one out or cancels it.
class TrustDeletionsView extends StatefulWidget {
  const TrustDeletionsView({super.key, required this.api});
  final TrustApi api;

  @override
  State<TrustDeletionsView> createState() => _TrustDeletionsViewState();
}

class _TrustDeletionsViewState extends State<TrustDeletionsView> {
  String? _status;
  bool? _executionEnabled;

  Future<({List<DeletionRequest> items, int total})> _fetch(int offset, int limit) async {
    final page = await widget.api.deletionRequests(status: _status, limit: limit, offset: offset);
    if (mounted && page.executionEnabled != _executionEnabled) {
      setState(() => _executionEnabled = page.executionEnabled);
    }
    return (items: page.items, total: page.total);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final warning = Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FilterDrop(
                key: const Key('deletion-filter-status'),
                label: s['status'],
                allLabel: s['all'],
                value: _status,
                values: {for (final v in deletionStatuses) v: s['deletion.$v']},
                onChanged: (v) => setState(() => _status = v),
              ),
              if (_executionEnabled == false)
                Padding(
                  padding: const EdgeInsets.only(top: ZSpace.sm),
                  child: Text(s['deletionOff'], key: const Key('deletion-off'), style: warning),
                ),
            ],
          ),
        ),
        Expanded(
          child: PagedView<DeletionRequest>(
            key: ValueKey(_status),
            fetch: _fetch,
            emptyText: s['deletionEmpty'],
            forbidden: trustForbidden(s),
            itemBuilder: (context, r) => ZCard(
              key: Key('deletion-${r.subject}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ZStatusBadge(
                    kind: switch (r.status) {
                      'pending' => ZStatusKind.pending,
                      'completed' => ZStatusKind.success,
                      _ => ZStatusKind.neutral,
                    },
                    label: s['deletion.${r.status}'],
                  ),
                  TrustLine(s['subject'], r.subject),
                  TrustLine(s['deletionRequested'], trustWhen(s, r.requestedAt)),
                  if (r.status == 'pending') TrustLine(s['deletionDue'], trustWhen(s, r.scheduledFor)),
                  if (r.lastAttemptAt != null) TrustLine(s['deletionAttempt'], trustWhen(s, r.lastAttemptAt!)),
                  if (r.endedAt != null) TrustLine(s['deletionEnded'], trustWhen(s, r.endedAt!)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
