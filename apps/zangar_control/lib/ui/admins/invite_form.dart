import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../../admin/admin_errors.dart';
import '../localization/admin_strings.dart';

/// Invite by Identity subject (103). Pops `true` once the operator is created; the page host
/// (`pushFormPage`) adds the unsaved-changes guard and the Back arrow.
class InviteForm extends StatefulWidget {
  const InviteForm({super.key, required this.api});
  final AdminApi api;

  @override
  State<InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<InviteForm> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _name = TextEditingController();
  String _role = 'support';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.invite(subject: _subject.text.trim(), displayName: _name.text.trim(), role: _role);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminErrorKey(e);
        });
      }
    }
  }

  String? Function(String?) _check(AdminStrings s, int max) => (v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return s['adRequired'];
    return t.length > max ? s['adTooLong'] : null;
  };

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings.of(context);
    final t = Theme.of(context).textTheme;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['adInviteTitle'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          Text(s['adInviteHint'], style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.md),
          TextFormField(
            key: const Key('invite-subject'),
            controller: _subject,
            decoration: InputDecoration(labelText: s['adSubject']),
            validator: _check(s, 128),
          ),
          const SizedBox(height: ZSpace.md),
          TextFormField(
            key: const Key('invite-name'),
            controller: _name,
            decoration: InputDecoration(labelText: s['adDisplayName']),
            validator: _check(s, 80),
          ),
          const SizedBox(height: ZSpace.md),
          DropdownButtonFormField<String>(
            key: const Key('invite-role'),
            initialValue: _role,
            isExpanded: true,
            decoration: InputDecoration(labelText: s['adRole']),
            items: [for (final r in operatorRoles) DropdownMenuItem(value: r, child: Text(s.role(r)))],
            onChanged: (v) => setState(() => _role = v ?? _role),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.md),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  s[_error!],
                  key: const Key('invite-error'),
                  style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).danger),
                ),
              ),
            ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('invite-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(s['adCreate']),
          ),
        ],
      ),
    );
  }
}
