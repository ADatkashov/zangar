import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Adds a Beauty operator by Keycloak subject. Returns whether one was added.
Future<bool> showBeautyInvite(BuildContext context, BeautyControlApi api) async =>
    await showDialog<bool>(context: context, builder: (_) => _InviteDialog(api: api)) ?? false;

class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.api});
  final BeautyControlApi api;

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _subject = TextEditingController();
  final _name = TextEditingController();
  String _role = 'support';
  bool _saving = false;

  @override
  void dispose() {
    _subject.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runBeauty(context,
        () => widget.api.inviteOperator(subject: _subject.text.trim(), name: _name.text.trim(), role: _role));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ready = _subject.text.trim().isNotEmpty && _name.text.trim().isNotEmpty && !_saving;
    return AlertDialog(
      title: Text(s['beautyInvite']),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('beauty-invite-subject'),
              controller: _subject,
              maxLength: 128,
              decoration: InputDecoration(labelText: s['beautySubject'], counterText: ''),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('beauty-invite-name'),
              controller: _name,
              maxLength: 80,
              decoration: InputDecoration(labelText: s['beautyName'], counterText: ''),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: ZSpace.sm),
            DropdownButtonFormField<String>(
              key: const Key('beauty-invite-role'),
              initialValue: _role,
              items: [
                for (final role in beautyOperatorRoles) DropdownMenuItem(value: role, child: Text(s['beautyRole_$role'])),
              ],
              onChanged: (v) => _role = v ?? _role,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
        FilledButton(key: const Key('beauty-invite-save'), onPressed: ready ? _save : null, child: Text(s['beautyInvite'])),
      ],
    );
  }
}
