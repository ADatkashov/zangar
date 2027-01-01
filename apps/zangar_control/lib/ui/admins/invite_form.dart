import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/admin_api.dart';
import '../../admin/admin_errors.dart';
import '../../shell/unsaved_guard.dart';
import '../form_page.dart';
import '../localization/admin_strings.dart';
import '../people_v31.dart';

/// Opens the invite form: a dialog over the list (V3.1 127:251510), a page on a narrow screen. Completes `true` once
/// the operator is created; both ask before unsaved input is dropped.
Future<bool?> showInviteForm(BuildContext context, AdminApi api) {
  if (MediaQuery.sizeOf(context).width < 600) return pushFormPage(context, InviteForm(api: api));
  return showDialog<bool>(
    context: context,
    builder: (_) => UnsavedChangesGuard(
      discardResult: false,
      child: Dialog(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: InviteForm(api: api, dialog: true)),
      ),
    ),
  );
}

/// Invite by Identity subject (103). Pops `true` once the operator is created.
class InviteForm extends StatefulWidget {
  const InviteForm({super.key, required this.api, this.dialog = false});
  final AdminApi api;
  final bool dialog;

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
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = AdminStrings.of(context);
    final z = ZV31.of(context);
    final children = [
      Text(s['adInvite'], style: ZV31Text.title.copyWith(color: z.ink)),
      _label(context, s['adSubjectLabel']),
      TextFormField(
        key: const Key('invite-subject'),
        controller: _subject,
        autofocus: widget.dialog,
        decoration: InputDecoration(hintText: s['adSubjectHint']),
        validator: _check(s, 128),
      ),
      _label(context, s['adDisplayName']),
      TextFormField(key: const Key('invite-name'), controller: _name, validator: _check(s, 80)),
      _label(context, s['adRole']),
      DropdownButtonFormField<String>(
        key: const Key('invite-role'),
        initialValue: _role,
        isExpanded: true,
        items: [for (final r in operatorRoles) DropdownMenuItem(value: r, child: Text(s.role(r)))],
        onChanged: (v) => setState(() => _role = v ?? _role),
      ),
      const SizedBox(height: 12),
      Text(s['adInviteHint'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(s[_error!], key: const Key('invite-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
          ),
        ),
      const SizedBox(height: 16),
      _actions(context, s),
    ];
    return Form(
      key: _form,
      child: widget.dialog
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            )
          : ListView(padding: const EdgeInsets.all(ZSpace.md), children: children),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      );

  Widget _actions(BuildContext context, AdminStrings s) {
    final submit = FilledButton(
      key: const Key('invite-submit'),
      onPressed: _busy ? null : _submit,
      child: Text(s['adCreate']),
    );
    if (!widget.dialog) return submit;
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 12,
      runSpacing: 8,
      children: [
        TextButton(
          key: const Key('form-back'),
          onPressed: () => Navigator.of(context).maybePop(false),
          child: Text(s['adCancel']),
        ),
        submit,
      ],
    );
  }
}
