import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../partners/partners_api.dart';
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

  Future<void> _link(Partner partner, Specialist specialist) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LinkDialog(api: widget.api, partner: partner, specialist: specialist),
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
                retry: () => setState(() => _partners = widget.api.partners()),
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
                      subtitle: Text(sp.linked ? s['onbLinked'] : s['onbNotLinked']),
                      leading: Icon(sp.linked ? Icons.link : Icons.link_off),
                      trailing: sp.linked ? null : IconButton(
                        tooltip: s['specialistLink'],
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        onPressed: () => _link(partner, sp),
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
