import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../partners/partners_api.dart';
import '../shell/unsaved_guard.dart';
import 'strings.dart';
import 'specialist_accounts_screen.dart';

/// Onboards a partner (the only way a business user gets a tenant) and then adds its specialists.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.api});
  final PartnersApi api;

  /// Full-screen route with the unsaved-changes guard (Back with typed input asks first).
  static Route<void> route(PartnersApi api) => MaterialPageRoute<void>(builder: (_) => UnsavedChangesGuard(discardResult: null, child: OnboardingScreen(api: api)));

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _partnerName = TextEditingController();
  final _partnerSubject = TextEditingController();
  final _specName = TextEditingController();
  final _specSubject = TextEditingController();
  Partner? _partner;
  final _added = <Specialist>[];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _partnerName.dispose();
    _partnerSubject.dispose();
    _specName.dispose();
    _specSubject.dispose();
    super.dispose();
  }

  String _message(Strings s, Object e) {
    if (e is ControlApiException) {
      if (e.status == 409) return s['onbConflict'];
      if (e.status == 400) return s['onbInvalid'];
      if (e.forbidden) return s['forbiddenBody'];
    }
    return s['onbFailed'];
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_sending) return; // single-flight: one tap, one request
    final s = Strings.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) setState(() => _sending = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = _message(s, e);
        });
      }
    }
  }

  Future<void> _createPartner() async {
    final s = Strings.of(context);
    if (_partnerName.text.trim().isEmpty || _partnerSubject.text.trim().isEmpty) {
      setState(() => _error = s['onbRequired']);
      return;
    }
    await _run(() async {
      final p = await widget.api.createPartner(name: _partnerName.text, memberSubject: _partnerSubject.text);
      _partner = p;
    });
  }

  Future<void> _addSpecialist() async {
    final s = Strings.of(context);
    if (_specName.text.trim().isEmpty) {
      setState(() => _error = s['onbRequired']);
      return;
    }
    await _run(() async {
      final sp = await widget.api.createSpecialist(_partner!.id, name: _specName.text, memberSubject: _specSubject.text);
      _added.add(sp);
      _specName.clear();
      _specSubject.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final partner = _partner;
    return Scaffold(
      appBar: AppBar(title: Text(s['onboarding'])),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        if (partner == null) ...[
          OutlinedButton.icon(
            onPressed: _sending ? null : () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => SpecialistAccountsScreen(api: widget.api)),
            ),
            icon: const Icon(Icons.groups_outlined),
            label: Text(s['specialistAccounts']),
          ),
          Text(s['onbPartnerHint'], style: t.bodyMedium?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('partner-name'), controller: _partnerName, maxLength: 120, decoration: InputDecoration(labelText: s['onbPartnerName'])),
          TextField(key: const Key('partner-subject'), controller: _partnerSubject, maxLength: 128, decoration: InputDecoration(labelText: s['onbSubject'], helperText: s['onbSubjectHelp'], helperMaxLines: 3)),
        ] else ...[
          Text(partner.name, key: const Key('partner-created'), style: t.headlineMedium),
          const SizedBox(height: ZSpace.xs),
          Text('${s['onbPartnerId']}: ${partner.id}', style: t.bodyMedium?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.lg),
          Text(s['onbSpecialists'], style: t.titleMedium),
          for (final sp in _added)
            ListTile(
              key: Key('specialist-${sp.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(sp.linked ? Icons.link : Icons.link_off),
              title: Text(sp.name),
              subtitle: Text(sp.linked ? s['onbLinked'] : s['onbNotLinked']),
            ),
          const SizedBox(height: ZSpace.sm),
          TextField(key: const Key('specialist-name'), controller: _specName, maxLength: 120, decoration: InputDecoration(labelText: s['onbSpecialistName'])),
          TextField(key: const Key('specialist-subject'), controller: _specSubject, maxLength: 128, decoration: InputDecoration(labelText: s['onbSubjectOptional'], helperText: s['onbSubjectHelp'], helperMaxLines: 3)),
        ],
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('onb-error'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: partner == null
              ? FilledButton(key: const Key('create-partner'), onPressed: _sending ? null : _createPartner, child: Text(s['onbCreatePartner']))
              : Row(children: [
                  Expanded(child: OutlinedButton(key: const Key('onb-done'), onPressed: _sending ? null : () => Navigator.of(context).pop(), child: Text(s['onbDone']))),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: FilledButton(key: const Key('add-specialist'), onPressed: _sending ? null : _addSpecialist, child: Text(s['onbAddSpecialist']))),
                ]),
        ),
      ),
    );
  }
}
