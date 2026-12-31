import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import '../shell/unsaved_guard.dart';
import 'localization/people_loc.dart';
import 'people_v31.dart';
import 'strings.dart';

/// Adds a specialist to an existing company with the onboarding call. True when one was created.
Future<bool> addSpecialist(BuildContext context, PartnersApi api, String partnerId) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => PeopleTheme(
        builder: (_) => UnsavedChangesGuard(
          discardResult: false,
          child: _AddSpecialistDialog(api: api, partnerId: partnerId),
        ),
      ),
    ) ??
    false;

class _AddSpecialistDialog extends StatefulWidget {
  const _AddSpecialistDialog({required this.api, required this.partnerId});
  final PartnersApi api;
  final String partnerId;

  @override
  State<_AddSpecialistDialog> createState() => _AddSpecialistDialogState();
}

class _AddSpecialistDialogState extends State<_AddSpecialistDialog> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.api.createSpecialist(widget.partnerId, name: _name.text, memberSubject: _subject.text);
      if (mounted) Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(p['addSpecialist'], style: ZV31Text.title.copyWith(color: z.ink)),
              const SizedBox(height: 16),
              TextField(
                key: const Key('add-specialist-name'),
                controller: _name,
                maxLength: 120,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: s['onbSpecialistName']),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('add-specialist-subject'),
                controller: _subject,
                maxLength: 128,
                decoration: InputDecoration(
                  labelText: s['onbSubjectOptional'],
                  helperText: s['onbSubjectHelp'],
                  helperMaxLines: 3,
                ),
              ),
              if (_failed) ...[
                const SizedBox(height: 8),
                Text(s['dirActionFailed'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                    onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                    child: Text(p['cancel']),
                  ),
                  FilledButton(
                    key: const Key('add-specialist-save'),
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(160, 48))),
                    onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
                    child: Text(p['add']),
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
