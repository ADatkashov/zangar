import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../specialists/specialist_profile_api.dart';
import 'localization/wire_strings.dart';
import 'wire_errors.dart';

/// Edit name, the three specialty labels and the experience; pops `true` once saved (hosted by `pushFormPage`, which adds the
/// unsaved-changes guard and Back).
class SpecialistEditForm extends StatefulWidget {
  const SpecialistEditForm({super.key, required this.api, required this.profile});
  final SpecialistProfileApi api;
  final SpecialistProfile profile;

  @override
  State<SpecialistEditForm> createState() => _SpecialistEditFormState();
}

class _SpecialistEditFormState extends State<SpecialistEditForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _ru = TextEditingController(text: widget.profile.specialtyRu ?? '');
  late final _kk = TextEditingController(text: widget.profile.specialtyKk ?? '');
  late final _en = TextEditingController(text: widget.profile.specialtyEn ?? '');
  late final _exp = TextEditingController(text: widget.profile.experienceYears?.toString() ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _ru, _kk, _en, _exp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.edit(
        widget.profile.id,
        name: _name.text,
        specialtyRu: _ru.text,
        specialtyKk: _kk.text,
        specialtyEn: _en.text,
        experienceYears: int.tryParse(_exp.text.trim()),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = wireErrorText(context, e);
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, {Key? key, int max = 80, String? Function(String?)? validator, TextInputType? type}) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: TextFormField(
      key: key,
      controller: c,
      maxLength: max,
      keyboardType: type,
      validator: validator,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(w['spfEditTitle'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: ZSpace.md),
          _field(_name, w['spfName'], key: const Key('spf-name'), max: 120, validator: (v) => (v ?? '').trim().isEmpty ? w['required'] : null),
          _field(_ru, '${w['spfSpecialty']} (RU)', key: const Key('spf-spec-ru')),
          _field(_kk, '${w['spfSpecialty']} (KK)'),
          _field(_en, '${w['spfSpecialty']} (EN)'),
          _field(
            _exp,
            w['spfExperience'],
            key: const Key('spf-exp'),
            max: 2,
            type: TextInputType.number,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final n = int.tryParse(t);
              return n == null || n < 0 || n > 60 ? w['spfExperienceRange'] : null;
            },
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_error!, key: const Key('spf-edit-error'))),
          FilledButton(key: const Key('spf-save'), onPressed: _busy ? null : _save, child: Text(w['save'])),
        ],
      ),
    );
  }
}
