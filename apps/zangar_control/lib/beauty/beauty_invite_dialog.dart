import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Adds a Beauty operator by Keycloak subject (V3.1 127:248300). Returns whether one was added.
Future<bool> showBeautyInvite(BuildContext context, BeautyControlApi api) async =>
    await showDialog<bool>(context: context, builder: (_) => PeopleTheme(builder: (_) => _InviteDialog(api: api))) ?? false;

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

  Widget _label(ZV31 z, String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final ready = _subject.text.trim().isNotEmpty && _name.text.trim().isNotEmpty && !_saving;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['beautyInvite'], style: ZV31Text.title.copyWith(color: z.ink)),
              _label(z, s['beautySubject']),
              TextField(
                key: const Key('beauty-invite-subject'),
                controller: _subject,
                maxLength: 128,
                decoration: InputDecoration(hintText: s['beautySubjectHint'], counterText: ''),
                onChanged: (_) => setState(() {}),
              ),
              _label(z, s['beautyPersonName']),
              TextField(
                key: const Key('beauty-invite-name'),
                controller: _name,
                maxLength: 80,
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => setState(() {}),
              ),
              _label(z, s['beautyColRole']),
              DropdownButtonFormField<String>(
                key: const Key('beauty-invite-role'),
                initialValue: _role,
                isExpanded: true,
                items: [
                  for (final role in beautyOperatorRoles) DropdownMenuItem(value: role, child: Text(s['beautyRole_$role'])),
                ],
                onChanged: (v) => _role = v ?? _role,
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(s['cancel']),
                  ),
                  FilledButton(
                    key: const Key('beauty-invite-save'),
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(180, 48))),
                    onPressed: ready ? _save : null,
                    child: Text(s['beautyAdd']),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
