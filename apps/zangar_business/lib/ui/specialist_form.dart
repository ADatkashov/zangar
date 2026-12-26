import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'invite_banner.dart';
import 'specialist_schedule_screen.dart';
import 'specialist_fields.dart';
import 'specialist_identity_card.dart';
import 'specialist_schedule_row.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

/// Add (existing == null), invite by phone (invite == true, B13) or edit one specialist.
class SpecialistForm extends StatefulWidget {
  const SpecialistForm({super.key, required this.api, this.services, this.existing, this.invite = false});
  final OrdersApi api;

  /// Source of the specialization drop-down; free text only without it.
  final ServicesApi? services;
  final Specialist? existing;
  final bool invite;

  @override
  State<SpecialistForm> createState() => _SpecialistFormState();
}

class _SpecialistFormState extends State<SpecialistForm> {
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
  List<WorkDay>? _schedule;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) _loadSchedule();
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

  Future<void> _loadSchedule() async {
    try {
      final days = await widget.api.specialistSchedule(widget.existing!.id);
      if (mounted) setState(() => _schedule = days.isEmpty ? null : days);
    } catch (_) {
      // summary stays hidden; the editor itself reports load failures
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

  Future<void> _openSchedule() async {
    final existing = widget.existing;
    if (existing == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpecialistScheduleScreen(api: widget.api, specialist: existing),
      ),
    );
    await _loadSchedule();
  }

  Widget _nameField(Strings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SpecialistFieldLabel(s['specialistFullName'], required: true),
      TextField(
        key: const Key('specialist-name'),
        controller: _name,
        maxLength: 120,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: s['specialistNameHint'], counterText: ''),
      ),
    ],
  );

  Widget _phoneField(Strings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SpecialistFieldLabel(s['companyPhone'], required: _inviteMode),
      SpecialistPhoneField(controller: _phone, locked: _phoneLocked),
    ],
  );

  Widget _specialtyFields(Strings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SpecialistFieldLabel(s['specialistSpecialty']),
      SpecialtyField(controller: _specialty, categories: _categories),
      const SizedBox(height: ZSpace.sm),
      SpecialistFieldLabel(s['specialistExperience']),
      TextField(
        key: const Key('specialist-experience'),
        controller: _experience,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(counterText: ''),
      ),
    ],
  );

  /// Invite (ref 68) leads with the phone in one card; add (ref 48) splits the
  /// specialization into its own card; edit (ref 50) keeps one titled card.
  List<Widget> _fieldCards(Strings s) {
    const gap = SizedBox(height: ZSpace.sm);
    final title = Text(s['teamMainInfo'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800));
    Widget card(List<Widget> children) => ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
    if (widget.existing == null && widget.invite) {
      return [card([_phoneField(s), gap, _nameField(s), gap, _specialtyFields(s)])];
    }
    final main = [title, gap, _nameField(s), gap, _phoneField(s)];
    if (widget.existing == null) {
      return [card(main), const SizedBox(height: ZSpace.md), card([_specialtyFields(s)])];
    }
    return [card([...main, gap, _specialtyFields(s)])];
  }

  /// Refs 48/50/68 card layout: identity header (edit) or invite banner, the fields,
  /// Pro-connection toggle (add) or schedule + link status + switches (edit). Role/employment-type tiles from the mocks
  /// have no backend semantics and are not reproduced.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final editing = widget.existing != null;
    final existing = widget.existing;
    Widget medallion(IconData icon) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Icon(icon, color: BizColors.brand, size: 22),
    );
    return UnsavedChangesGuard(controllers: [_name, _phone, _specialty, _experience], child: Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editing) ...[SpecialistIdentityCard(specialist: existing!), const SizedBox(height: ZSpace.md)],
            if (!editing && widget.invite) ...[const InviteIntroBanner(), const SizedBox(height: ZSpace.md)],
            ..._fieldCards(s),
            const SizedBox(height: ZSpace.md),
            if (!editing && !widget.invite)
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s['proConnectionTitle'],
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          key: const Key('specialist-pro-info'),
                          tooltip: s['proConnectionTitle'],
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: Text(s['proConnectionTitle']),
                              content: Text(s['linkHowBody']),
                              actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
                            ),
                          ),
                          icon: Icon(Icons.info_outline, color: z.muted, size: 20),
                        ),
                        Switch(
                          key: const Key('specialist-invite-toggle'),
                          value: _inviteMode,
                          activeThumbColor: Colors.white,
                          activeTrackColor: BizColors.brand,
                          onChanged: _busy ? null : (v) => setState(() => _inviteMode = v),
                        ),
                      ],
                    ),
                    Text(
                      _inviteMode ? s['proConnectionOnHint'] : s['linkHint'],
                      style: theme.textTheme.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            if (editing) ...[
              SpecialistScheduleRow(days: _schedule, onTap: _openSchedule),
              const SizedBox(height: ZSpace.md),
              ZCard(
                child: Row(
                  children: [
                    medallion(Icons.phone_android_outlined),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['proConnectionTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                          Text(s['proLinkManaged'], style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(child: Container(
                      key: const Key('specialist-form-link-pill'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: existing!.linked ? BizColors.successSurface : z.skeleton,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            existing.linked ? Icons.check_circle : Icons.info_outline,
                            size: 14,
                            color: existing.linked ? BizColors.success : z.muted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              existing.linked ? s['linked'] : s['notLinked'],
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: existing.linked ? BizColors.success : z.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              ZCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      key: const Key('specialist-available'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(s['onShift']),
                      subtitle: Text(s['onShiftHint']),
                      value: _available,
                      onChanged: _active ? (v) => setState(() => _available = v) : null,
                    ),
                    SwitchListTile(
                      key: const Key('specialist-active'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(s['employed']),
                      subtitle: Text(s['employedHint']),
                      value: _active,
                      onChanged: (v) => setState(() => _active = v),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) _errorText(z),
            if (!editing && _inviteMode) ...[const SizedBox(height: ZSpace.md), const InviteSmsNote()],
            const SizedBox(height: ZSpace.md),
            FilledButton.icon(
              key: const Key('specialist-save'),
              icon: !editing && _inviteMode ? const Icon(Icons.send_outlined) : null,
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              label: Text(
                editing
                    ? s['svcSaveChanges']
                    : _inviteMode
                    ? s['inviteSubmit']
                    : s['addEmployeeSubmit'],
              ),
            ),
          ],
        ),
      ),
    ));
  }

  Widget _errorText(ZangarColors z) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: Text(
      _error!,
      key: const Key('specialist-error'),
      style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
    ),
  );
}


/// Full-screen wrapper for [SpecialistForm] (refs 48/50): violet header over
/// the card layout, replacing the old bottom sheet at every entry point.
class SpecialistFormScreen extends StatelessWidget {
  const SpecialistFormScreen({super.key, required this.api, this.services, this.existing, this.invite = false});
  final OrdersApi api;
  final ServicesApi? services;
  final Specialist? existing;
  final bool invite;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final editing = existing != null;
    return Scaffold(
      appBar: BizAppBar(
        title: Text(
          editing
              ? s['employeeFormEditTitle']
              : invite
              ? s['inviteSpecialist']
              : s['employeeFormAddTitle'],
        ),
      ),
      body: SpecialistForm(api: api, services: services, existing: existing, invite: invite),
    );
  }
}
