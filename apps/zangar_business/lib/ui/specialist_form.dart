import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'specialist_fields.dart';
import 'strings.dart';
import 'team_v31.dart';
import 'unsaved_changes_guard.dart';

/// Add (existing == null), invite by phone (invite == true, B13) or edit one specialist (BZ-V3-071/073).
class SpecialistFormScreen extends StatefulWidget {
  const SpecialistFormScreen({super.key, required this.api, this.services, this.existing, this.invite = false});
  final OrdersApi api;

  /// Source of the specialization drop-down; free text only without it.
  final ServicesApi? services;
  final Specialist? existing;
  final bool invite;

  @override
  State<SpecialistFormScreen> createState() => _SpecialistFormState();
}

class _SpecialistFormState extends State<SpecialistFormScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.existing?.phone ?? (widget.existing == null ? specialistPhonePrefix : ''));
  // Locked only once the number is the Pro account link; a mistyped one can still be fixed before that.
  late final bool _phoneLocked = (widget.existing?.linked ?? false) && (widget.existing?.phone?.isNotEmpty ?? false);
  List<ServiceCategory> _categories = const [];
  String _storedSpecialty = '';
  late final TextEditingController _specialty = TextEditingController();
  late final TextEditingController _experience = TextEditingController(text: widget.existing?.experienceYears?.toString() ?? '');
  late bool _active = widget.existing?.active ?? true;
  late bool _available = widget.existing?.available ?? true;
  bool _busy = false;
  bool _prefilled = false;
  String? _error;
  late bool _inviteMode = widget.invite;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await widget.services?.categories() ?? const <ServiceCategory>[];
      if (mounted) setState(() => _categories = categories);
    } catch (_) {
      // the field stays free text
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      _prefilled = true;
      _specialty.text = widget.existing?.specialtyFor(Strings.of(context).lang) ?? '';
      _storedSpecialty = _specialty.text;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _specialty.dispose();
    _experience.dispose();
    super.dispose();
  }

  String? _validate(Strings s) {
    if (_name.text.trim().isEmpty) return s['nameRequired'];
    if (!_inviteMode) return null;
    final phone = normalizeSpecialistPhone(_phone.text);
    if (phone == null) return s['phoneRequired'];
    return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phone) ? null : s['specialistPhoneFormat'];
  }

  /// A newly picked category fills all three languages; typed text keeps to the current one.
  ({String? ru, String? kk, String? en}) _specialtyValues(String lang) {
    final text = _specialty.text.trim();
    if (text.isEmpty) return (ru: null, kk: null, en: null);
    for (final c in _categories) {
      if (text != _storedSpecialty && c.title(lang) == text) return (ru: c.titleRu, kk: c.titleKk, en: c.titleEn);
    }
    return (ru: lang == 'ru' ? text : null, kk: lang == 'kk' ? text : null, en: lang == 'en' ? text : null);
  }

  Future<void> _submit(String lang) async {
    final specialty = _specialtyValues(lang);
    final experience = int.tryParse(_experience.text.trim());
    // A locked number is not resent: the server keeps the stored one.
    final phone = _phoneLocked ? null : normalizeSpecialistPhone(_phone.text);
    final e = widget.existing;
    if (e != null) {
      await widget.api.updateSpecialist(
        e.id,
        name: _name.text,
        active: _active,
        available: _available,
        phone: phone,
        specialtyRu: specialty.ru,
        specialtyKk: specialty.kk,
        specialtyEn: specialty.en,
        experienceYears: experience,
      );
    } else if (_inviteMode) {
      await widget.api.inviteSpecialist(
        _name.text,
        phone: phone!,
        specialtyRu: specialty.ru,
        specialtyKk: specialty.kk,
        specialtyEn: specialty.en,
        experienceYears: experience,
      );
    } else {
      await widget.api.addSpecialist(
        _name.text,
        phone: phone,
        specialtyRu: specialty.ru,
        specialtyKk: specialty.kk,
        specialtyEn: specialty.en,
        experienceYears: experience,
      );
    }
  }

  String _failureText(Strings s, Object error) {
    if (error is! OrdersApiException) return s['actionFailed'];
    if (error.hasLiveJobs) return s['hasLiveJobs'];
    return error.code == 'specialist_already_exists' ? s['specialistPhoneTaken'] : s['actionFailed'];
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final invalid = _validate(s);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _submit(s.lang);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _failureText(s, e);
        });
      }
    }
  }

  List<Widget> _fields(Strings s) {
    final name = TeamField(
      label: s['specialistFullName'],
      child: TextField(
        key: const Key('specialist-name'),
        controller: _name,
        maxLength: 120,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: s['specialistNameHint'], hintMaxLines: 2, counterText: ''),
      ),
    );
    final phone = TeamField(label: s['companyPhone'], child: SpecialistPhoneField(controller: _phone, locked: _phoneLocked));
    return [
      // An invitation goes to the phone, so it leads there.
      if (_inviteScreen) ...[phone, name] else ...[name, phone],
      TeamField(label: s['specialistSpecialty'], child: SpecialtyField(controller: _specialty, categories: _categories)),
      TeamField(
        label: s['specialistExperience'],
        child: TextField(
          key: const Key('specialist-experience'),
          controller: _experience,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(counterText: ''),
        ),
      ),
    ];
  }

  bool get _inviteScreen => widget.existing == null && widget.invite;

  Widget _toggle(Key key, String title, String? hint, bool value, ValueChanged<bool>? onChanged) => SwitchListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: hint == null ? null : Text(hint),
    value: value,
    onChanged: onChanged,
  );

  /// Adding also offers the invitation by phone: the add contract takes no shift or employment
  /// flags, so those switches exist on edit only.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return TeamPage(
      title: widget.existing != null ? s['employeeFormEditTitle'] : (widget.invite ? s['inviteSpecialist'] : s['employeeFormAddTitle']),
      builder: _form,
      bottom: _submitButton,
    );
  }

  Widget _form(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final editing = widget.existing != null;
    final caption = ZV31Text.caption.copyWith(color: z.inkMuted);
    return UnsavedChangesGuard(
      controllers: [_name, _phone, _specialty, _experience],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        children: [
          ..._fields(s),
          if (editing) ...[
            _toggle(const Key('specialist-active'), s['employedShort'], null, _active, (v) => setState(() => _active = v)),
            _toggle(
              const Key('specialist-available'),
              s['onShift'],
              null,
              _available,
              _active ? (v) => setState(() => _available = v) : null,
            ),
          ],
          if (!editing && !widget.invite) ...[
            _toggle(
              const Key('specialist-invite-toggle'),
              s['proConnectionTitle'],
              _inviteMode ? s['proConnectionOnHint'] : null,
              _inviteMode,
              _busy ? null : (v) => setState(() => _inviteMode = v),
            ),
            if (!_inviteMode) Text(s['linkHint'], style: caption),
          ],
          if (_inviteMode) ...[const SizedBox(height: 8), Text(s['inviteSmsNote'], key: const Key('invite-sms-note'), style: caption)],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, key: const Key('specialist-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
          ],
        ],
      ),
    );
  }

  Widget _submitButton(BuildContext context) {
    final s = Strings.of(context);
    final editing = widget.existing != null;
    return FilledButton(
      key: const Key('specialist-save'),
      onPressed: _busy ? null : _save,
      child: Text(
        editing ? s['svcSaveChanges'] : (_inviteMode ? s['inviteSubmit'] : s['addEmployeeSubmit']),
        textAlign: TextAlign.center,
      ),
    );
  }
}
