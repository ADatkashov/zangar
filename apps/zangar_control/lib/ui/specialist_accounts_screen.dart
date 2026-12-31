import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../partners/partners_api.dart';
import '../shell/unsaved_guard.dart';
import 'strings.dart';

class SpecialistAccountsScreen extends StatefulWidget {
  const SpecialistAccountsScreen({super.key, required this.api});

  final PartnersApi api;

  @override
  State<SpecialistAccountsScreen> createState() => _SpecialistAccountsScreenState();
}

class _SpecialistAccountsScreenState extends State<SpecialistAccountsScreen> {
  late Future<List<Partner>> _partners;
  Future<List<Specialist>>? _team;
  Partner? _partner;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _partners = widget.api.partners();
  }

  void _select(Partner partner) {
    setState(() {
      _partner = partner;
      _team = widget.api.specialists(partner.id);
    });
  }

  Future<void> _runAction(Specialist specialist, Future<void> Function() action) async {
    if (_busyId != null) return;
    final s = Strings.of(context);
    setState(() => _busyId = specialist.id);
    try {
      await action();
      final partner = _partner;
      if (partner != null) _select(partner);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _toggleVerified(Specialist specialist) =>
      _runAction(specialist, () => widget.api.setSpecialistVerified(specialist.id, !specialist.verified));

  Future<void> _toggleRestricted(Specialist specialist) async {
    final s = Strings.of(context);
    if (!specialist.restricted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s['specialistRestrict']),
          content: Text(s['specialistRestrictBody']),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
            FilledButton(
              key: const Key('restrict-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s['specialistRestrict']),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _runAction(specialist, () => widget.api.setSpecialistRestricted(specialist.id, !specialist.restricted));
  }

  Future<void> _link(Partner partner, Specialist specialist) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UnsavedChangesGuard(discardResult: null, child: _LinkDialog(api: widget.api, partner: partner, specialist: specialist)),
    );
    if (mounted && saved == true) _select(partner);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final team = _team;
    final partner = _partner;
    return Scaffold(
      appBar: AppBar(title: Text(s['specialistAccounts'])),
      body: team == null || partner == null
          ? FutureBuilder<List<Partner>>(
              future: _partners,
              builder: (context, snapshot) => _results(
                snapshot,
                empty: s['specialistNoPartners'],
                retry: () => setState(() { _partners = widget.api.partners(); }),
                tile: (p) => ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(p.name),
                  subtitle: Text(p.id),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _select(p),
                ),
              ),
            )
          : Column(children: [
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: Text(partner.name),
                subtitle: Text(s['specialistPartner']),
                onTap: () => setState(() {
                  _partner = null;
                  _team = null;
                }),
              ),
              Expanded(
                child: FutureBuilder<List<Specialist>>(
                  future: team,
                  builder: (context, snapshot) => _results(
                    snapshot,
                    empty: s['specialistNoTeam'],
                    retry: () => _select(partner),
                    tile: (sp) => ListTile(
                      title: Text(sp.name),
                      subtitle: Text([
                        sp.linked ? s['onbLinked'] : s['onbNotLinked'],
                        sp.verified ? s['specialistVerified'] : s['specialistNotVerified'],
                        if (sp.restricted) s['specialistRestricted'],
                      ].join(' · ')),
                      leading: Icon(sp.linked ? Icons.link : Icons.link_off),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (AccessScope.can(context, Perm.catalogWrite))
                          IconButton(
                            key: Key('verify-${sp.id}'),
                            tooltip: sp.verified ? s['specialistUnverify'] : s['specialistVerify'],
                            icon: Icon(sp.verified ? Icons.verified : Icons.verified_outlined),
                            color: sp.verified ? Colors.green : null,
                            onPressed: _busyId != null ? null : () => _toggleVerified(sp),
                          ),
                          if (AccessScope.can(context, Perm.catalogWrite))
                          IconButton(
                            key: Key('restrict-${sp.id}'),
                            tooltip: sp.restricted ? s['specialistUnrestrict'] : s['specialistRestrict'],
                            icon: Icon(sp.restricted ? Icons.lock_open_outlined : Icons.block_outlined),
                            color: sp.restricted ? Colors.red : null,
                            onPressed: _busyId != null ? null : () => _toggleRestricted(sp),
                          ),
                          if (!sp.linked && AccessScope.can(context, Perm.partnersManage))
                            IconButton(
                              tooltip: s['specialistLink'],
                              icon: const Icon(Icons.person_add_alt_1_outlined),
                              onPressed: _busyId != null ? null : () => _link(partner, sp),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _results<T>(
    AsyncSnapshot<List<T>> snapshot, {
    required String empty,
    required VoidCallback retry,
    required Widget Function(T) tile,
  }) {
    final s = Strings.of(context);
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return ZStateView(icon: Icons.cloud_off_outlined, title: s['dirFailed'], actionLabel: s['retry'], onAction: retry);
    }
    final items = snapshot.requireData;
    if (items.isEmpty) return ZStateView(icon: Icons.group_outlined, title: empty);
    return ListView.separated(
      itemCount: items.length,
      itemBuilder: (context, index) => tile(items[index]),
      separatorBuilder: (context, index) => const Divider(height: 1),
    );
  }
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog({required this.api, required this.partner, required this.specialist});

  final PartnersApi api;
  final Partner partner;
  final Specialist specialist;

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _subject = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final s = Strings.of(context);
    final subject = _subject.text.trim();
    if (subject.isEmpty) {
      setState(() => _error = s['onbRequired']);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.linkSpecialist(widget.partner.id, widget.specialist.id, subject);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ControlApiException && e.status == 409
              ? s['specialistLinkConflict']
              : s['onbFailed'];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(s['specialistLink']),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.specialist.name),
        TextField(
          controller: _subject,
          enabled: !_saving,
          maxLength: 128,
          decoration: InputDecoration(
            labelText: s['onbSubject'],
            helperText: s['onbSubjectHelp'],
            helperMaxLines: 3,
            errorText: _error,
            errorMaxLines: 3,
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(s['specialistLink'])),
      ],
    );
  }
}
