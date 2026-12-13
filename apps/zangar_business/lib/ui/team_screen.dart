import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'employee_screen.dart';
import 'schedule_screen.dart';
import 'strings.dart';
import 'team_stats_screen.dart';

/// The company's specialists. The partner adds a specialist, renames, switches the shift and ends the employment; the server enforces the
/// rules (e.g. no deactivation with live jobs). Linking a login account stays with ZANGAR.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  List<Specialist>? _list;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final l = await widget.api.specialists();
      if (!mounted) return;
      setState(() => _list = l);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _edit([Specialist? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => SpecialistForm(api: widget.api, existing: existing),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _invite() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => SpecialistForm(api: widget.api, invite: true),
    );
    if (saved == true && mounted) _load();
  }

  /// The card opens the employee profile; editing one field stays a sheet from there.
  Future<void> _openProfile(Specialist person) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EmployeeScreen(api: widget.api, specialist: person)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['team']), actions: [
        IconButton(
          key: const Key('open-team-stats'),
          tooltip: s['teamStatsTitle'],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TeamStatsScreen(api: widget.api))),
          icon: const Icon(Icons.insights_outlined),
        ),
        IconButton(
          key: const Key('open-schedule'),
          tooltip: s['scheduleTitle'],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScheduleScreen(api: widget.api))),
          icon: const Icon(Icons.calendar_month_outlined),
        ),
        IconButton(key: const Key('team-invite'), tooltip: s['inviteSpecialist'], onPressed: _invite, icon: const Icon(Icons.mail_outline)),
        IconButton(key: const Key('refresh-team'), tooltip: s['refresh'], onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: FloatingActionButton.extended(key: const Key('add-specialist'), onPressed: () => _edit(), icon: const Icon(Icons.person_add_alt), label: Text(s['addSpecialist'])),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _list == null) {
      return ZErrorState(key: const Key('team-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final l = _list;
    if (l == null) return const Center(child: CircularProgressIndicator());
    if (l.isEmpty) return ZEmptyState(key: const Key('team-empty'), title: s['teamEmptyTitle'], message: s['teamEmptyBody'], actionLabel: s['addSpecialist'], onAction: _edit);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 96),
      itemCount: l.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
      itemBuilder: (_, i) => ZCard(
        key: Key('specialist-${l[i].id}'),
        onTap: () => _openProfile(l[i]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l[i].name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
            ZStatusBadge(kind: l[i].linked ? ZStatusKind.success : ZStatusKind.neutral, label: l[i].linked ? s['linked'] : s['notLinked']),
            if (l[i].inviteStatus == 'pending')
              ZStatusBadge(key: Key('specialist-invite-${l[i].id}'), kind: ZStatusKind.pending, label: s['invitePending'])
            else if (l[i].inviteStatus == 'expired')
              ZStatusBadge(key: Key('specialist-invite-${l[i].id}'), kind: ZStatusKind.declined, label: s['inviteExpired']),
            if (!l[i].active)
              ZStatusBadge(kind: ZStatusKind.declined, label: s['inactive'])
            else
              ZStatusBadge(kind: l[i].available ? ZStatusKind.confirmed : ZStatusKind.pending, label: l[i].available ? s['onShift'] : s['offShift']),
          ]),
        ]),
      ),
    );
  }
}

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
    if (widget.invite && _phone.text.trim().isEmpty) {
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
      if (e == null && widget.invite) {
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(editing ? s['editSpecialist'] : widget.invite ? s['inviteSpecialist'] : s['addSpecialist'], style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('specialist-name'), controller: _name, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: s['specialistName'])),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('specialist-phone'), controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: s['companyPhone'])),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('specialist-specialty'), controller: _specialty, maxLength: 80, decoration: InputDecoration(labelText: s['specialistSpecialty'])),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('specialist-experience'), controller: _experience, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s['specialistExperience'])),
          if (editing) ...[
            SwitchListTile(key: const Key('specialist-available'), contentPadding: EdgeInsets.zero, title: Text(s['onShift']), subtitle: Text(s['onShiftHint']), value: _available, onChanged: _active ? (v) => setState(() => _available = v) : null),
            SwitchListTile(key: const Key('specialist-active'), contentPadding: EdgeInsets.zero, title: Text(s['employed']), subtitle: Text(s['employedHint']), value: _active, onChanged: (v) => setState(() => _active = v)),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: Text(widget.invite ? s['inviteHint'] : s['linkHint'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
            ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_error!, key: const Key('specialist-error'), style: TextStyle(color: z.danger, fontWeight: FontWeight.w600))),
          FilledButton(key: const Key('specialist-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['save'])),
        ]),
      ),
    );
  }
}
