import 'package:material_ui/material_ui.dart';

import '../../admin/admin_api.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/admin_strings.dart';

typedef RoleChoice = ({String role, String? reason});

/// Optional free-text reason (max 500 as on the server); empty -> null.
TextField _reasonField(TextEditingController c, String label, {Key? key}) => TextField(
  key: key ?? const Key('reason-field'),
  controller: c,
  maxLength: 500,
  minLines: 1,
  maxLines: 3,
  decoration: InputDecoration(labelText: label),
);

String? _clean(String v) => v.trim().isEmpty ? null : v.trim();

/// Role change: pick a role other than the current one, optional reason. Null when cancelled.
Future<RoleChoice?> showRoleDialog(BuildContext context, Operator op) {
  final s = AdminStrings.of(context);
  final reason = TextEditingController();
  String role = op.role;
  return showDialog<RoleChoice>(
    context: context,
    builder: (ctx) => UnsavedChangesGuard(
      discardResult: null,
      isDirty: () => role != op.role || reason.text.isNotEmpty,
      child: StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(s['adChangeRole']),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(op.displayName, style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('role-field'),
                initialValue: role,
                isExpanded: true,
                decoration: InputDecoration(labelText: s['adNewRole']),
                items: [
                  for (final r in operatorRoles) DropdownMenuItem(value: r, child: Text(s.role(r))),
                ],
                onChanged: (v) => set(() => role = v ?? role),
              ),
              const SizedBox(height: 12),
              _reasonField(reason, s['adReason']),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s['adCancel'])),
          FilledButton(
            key: const Key('role-confirm'),
            onPressed: role == op.role ? null : () => Navigator.of(ctx).pop((role: role, reason: _clean(reason.text))),
            child: Text(s['adSave']),
          ),
        ],
      ),
    ),
    ),
  );
}

/// Confirmation with a reason field. Returns the reason ('' when left empty) or null when cancelled.
/// With [required] the confirm button stays disabled until a reason is typed (client block).
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  String? label,
  bool required = false,
}) {
  final s = AdminStrings.of(context);
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => UnsavedChangesGuard(
      discardResult: null,
      child: StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(body),
              const SizedBox(height: 12),
              TextField(
                key: const Key('reason-field'),
                controller: reason,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => set(() {}),
                decoration: InputDecoration(labelText: label ?? s['adReason']),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s['adCancel'])),
          FilledButton(
            key: const Key('reason-confirm'),
            onPressed: required && reason.text.trim().isEmpty ? null : () => Navigator.of(ctx).pop(reason.text.trim()),
            child: Text(confirm),
          ),
        ],
      ),
    ),
    ),
  );
}
