import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'specialist_schedule_screen.dart';
import 'strings.dart';

/// Add (existing == null), invite by phone (invite == true, B13) or edit one specialist.
class SpecialistForm extends StatefulWidget {
  const SpecialistForm({super.key, required this.api, this.existing, this.invite = false});
  final OrdersApi api;
  final Specialist? existing;
  final bool invite;

  @override
  State<SpecialistForm> createState() => _SpecialistFormState();
}

class _SpecialistFormState extends State<SpecialistForm> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.existing?.phone ?? '');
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
  }

  Future<void> _loadSchedule() async {
    try {
      final days = await widget.api.specialistSchedule(widget.existing!.id);
      if (mounted) setState(() => _schedule = days.isEmpty ? null : days);
    } catch (_) {
      // summary stays hidden; the editor itself reports load failures
    }
  }

  /// Uniform-range summary («Пн – Сб, 09:00 – 19:00») or null without personal hours.
  String? _scheduleSummary(Strings s) {
    final days = _schedule;
    if (days == null || days.isEmpty) return null;
    final sorted = <WorkDay>[...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
    if (!sorted.every((d) => d.start == sorted.first.start && d.end == sorted.first.end)) {
      return null;
    }
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    final contiguous = sorted.every((d) => d.weekday == sorted.first.weekday + sorted.indexOf(d));
    final range = contiguous
        ? (sorted.length == 1
              ? labels[sorted.first.weekday - 1]
              : '${labels[sorted.first.weekday - 1]} – ${labels[sorted.last.weekday - 1]}')
        : [for (final d in sorted) labels[d.weekday - 1]].join(', ');
    return '$range, ${sorted.first.start} – ${sorted.first.end}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      _prefilled = true;
      _specialty.text = widget.existing?.specialtyFor(Strings.of(context).lang) ?? '';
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

  Future<void> _save() async {
    final s = Strings.of(context);
    if (_name.text.trim().isEmpty) {
      setState(() => _error = s['nameRequired']);
      return;
    }
    if (_inviteMode && _phone.text.trim().isEmpty) {
      setState(() => _error = s['phoneRequired']);
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      final lang = s.lang;
      final specialty = _specialty.text.trim().isEmpty ? null : _specialty.text.trim();
      final experience = int.tryParse(_experience.text.trim());
      final phone = _phone.text.trim().isEmpty ? null : _phone.text.trim();
      if (e == null && _inviteMode) {
        await widget.api.inviteSpecialist(
          _name.text,
          phone: phone!,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      } else if (e == null) {
        await widget.api.addSpecialist(
          _name.text,
          phone: phone,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      } else {
        await widget.api.updateSpecialist(
          e.id,
          name: _name.text,
          active: _active,
          available: _available,
          phone: phone,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on OrdersApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.hasLiveJobs
              ? s['hasLiveJobs']
              : e.code == 'specialist_already_exists'
              ? s['specialistPhoneTaken']
              : s['actionFailed'];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['actionFailed'];
        });
      }
    }
  }

  Widget _fieldLabel(Strings s, String text, {bool required = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: text),
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xFFE5484D)),
              ),
          ],
        ),
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  String get _initials {
    final parts = (widget.existing?.name ?? _name.text).trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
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

  /// Refs 48/50 card layout: identity header (edit), «Основная информация»,
  /// specialty, Pro-connection toggle (add/invite) or schedule + link status
  /// (edit), status switches (edit). Role/employment-type tiles from the mocks
  /// have no backend semantics and are not reproduced.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final editing = widget.existing != null;
    final existing = widget.existing;
    final activeOn = (existing?.active ?? true) && (existing?.available ?? true);
    Widget medallion(IconData icon) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Icon(icon, color: const Color(0xFF7025EF), size: 22),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editing) ...[
              ZCard(
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF2E2350) : const Color(0xFFEAE3FC),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _initials,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: const Color(0xFF7025EF),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            existing!.name,
                            key: const Key('specialist-form-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (existing.specialtyFor(s.lang) != null)
                            Text(
                              existing.specialtyFor(s.lang)!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(color: z.muted),
                            ),
                          const SizedBox(height: ZSpace.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: activeOn ? const Color(0xFFD9FBE7) : z.skeleton,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: activeOn ? const Color(0xFF16A34A) : z.muted,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    !existing.active
                                        ? s['inactive']
                                        : existing.available
                                        ? s['employeeActive']
                                        : s['offShift'],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: activeOn ? const Color(0xFF067647) : z.muted,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
            ],
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s['teamMainInfo'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: ZSpace.sm),
                  _fieldLabel(s, s['specialistFullName'], required: true),
                  TextField(
                    key: const Key('specialist-name'),
                    controller: _name,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(hintText: s['specialistNameHint'], counterText: ''),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  _fieldLabel(s, s['companyPhone'], required: _inviteMode),
                  TextField(
                    key: const Key('specialist-phone'),
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.phone_outlined, color: Color(0xFF7025EF)),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  _fieldLabel(s, s['specialistSpecialty']),
                  TextField(
                    key: const Key('specialist-specialty'),
                    controller: _specialty,
                    maxLength: 80,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF)),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  _fieldLabel(s, s['specialistExperience']),
                  TextField(
                    key: const Key('specialist-experience'),
                    controller: _experience,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(counterText: ''),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            if (!editing)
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
                          activeTrackColor: const Color(0xFF7025EF),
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
              )
            else ...[
              ZCard(
                child: InkWell(
                  key: const Key('specialist-form-schedule'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: _openSchedule,
                  child: Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Row(
                      children: [
                        medallion(Icons.schedule_outlined),
                        const SizedBox(width: ZSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['workScheduleTitle'],
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                _scheduleSummary(s) ?? '—',
                                key: const Key('specialist-form-schedule-value'),
                                style: theme.textTheme.bodyMedium?.copyWith(color: z.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: z.muted),
                      ],
                    ),
                  ),
                ),
              ),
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
                    Container(
                      key: const Key('specialist-form-link-pill'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: existing!.linked ? const Color(0xFFD9FBE7) : z.skeleton,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            existing.linked ? Icons.check_circle : Icons.info_outline,
                            size: 14,
                            color: existing.linked ? const Color(0xFF067647) : z.muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            existing.linked ? s['linked'] : s['notLinked'],
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: existing.linked ? const Color(0xFF067647) : z.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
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
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.sm),
                child: Text(
                  _error!,
                  key: const Key('specialist-error'),
                  style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: ZSpace.md),
            FilledButton(
              key: const Key('specialist-save'),
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(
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
    );
  }
}

/// Full-screen wrapper for [SpecialistForm] (refs 48/50): violet header over
/// the card layout, replacing the old bottom sheet at every entry point.
class SpecialistFormScreen extends StatelessWidget {
  const SpecialistFormScreen({super.key, required this.api, this.existing, this.invite = false});
  final OrdersApi api;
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
      body: SpecialistForm(api: api, existing: existing, invite: invite),
    );
  }
}
