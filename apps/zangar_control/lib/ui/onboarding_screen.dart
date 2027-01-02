import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../partners/partners_api.dart';
import '../shell/shell_page.dart';
import '../shell/unsaved_guard.dart';
import 'strings.dart';
import 'catalog/catalog_v31.dart' show V31Labelled;
import 'finance_v31.dart';

/// Opens the onboarding page on the second card with the company chosen; completes once the operator left it.
Future<void> addSpecialist(BuildContext context, PartnersApi api, String partnerId) =>
    Navigator.of(context).push(OnboardingScreen.route(api, partnerId: partnerId));

/// Onboards a partner (the only way a business user gets a tenant) and then adds its specialists.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.api, this.partnerId});
  final PartnersApi api;

  /// The company the second card starts with.
  final String? partnerId;

  /// Full-screen route with the unsaved-changes guard (Back with typed input asks first).
  static Route<void> route(PartnersApi api, {String? partnerId}) => MaterialPageRoute<void>(
    builder: (_) => UnsavedChangesGuard(
      discardResult: null,
      child: OnboardingScreen(api: api, partnerId: partnerId),
    ),
  );

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _partnerName = TextEditingController();
  final _partnerSubject = TextEditingController();
  final _specName = TextEditingController();
  final _specSubject = TextEditingController();
  Partner? _partner;
  List<Partner> _partners = const [];
  late String? _partnerId = widget.partnerId;
  final _added = <Specialist>[];
  bool _sending = false;
  bool _partnersFailed = false;
  String? _error;
  String _errorCard = 'partner';

  @override
  void initState() {
    super.initState();
    _loadPartners();
  }

  /// The list only feeds the company choice of the second card; a failure leaves the choice empty with a retry.
  Future<void> _loadPartners() async {
    setState(() => _partnersFailed = false);
    try {
      final list = await widget.api.partners();
      if (!mounted) return;
      setState(() => _partners = [...list, if (_partner != null && list.every((p) => p.id != _partner!.id)) _partner!]);
    } on Object {
      if (mounted) setState(() => _partnersFailed = true);
    }
  }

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

  Future<void> _run(String card, Future<void> Function() action) async {
    if (_sending) return; // single-flight: one tap, one request
    final s = Strings.of(context);
    setState(() {
      _sending = true;
      _error = null;
      _errorCard = card;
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
      setState(() {
        _errorCard = 'partner';
        _error = s['onbRequired'];
      });
      return;
    }
    await _run('partner', () async {
      final p = await widget.api.createPartner(name: _partnerName.text, memberSubject: _partnerSubject.text);
      _partner = p;
      _partnerId = p.id;
      _partners = [..._partners.where((other) => other.id != p.id), p];
      _partnerName.clear();
      _partnerSubject.clear();
    });
  }

  Future<void> _addSpecialist() async {
    final s = Strings.of(context);
    if (_partnerId == null || _specName.text.trim().isEmpty) {
      setState(() {
        _errorCard = 'specialist';
        _error = s['onbRequired'];
      });
      return;
    }
    await _run('specialist', () async {
      final sp = await widget.api.createSpecialist(_partnerId!, name: _specName.text, memberSubject: _specSubject.text);
      _added.add(sp);
      _specName.clear();
      _specSubject.clear();
    });
  }

  Widget _field(String key, TextEditingController c, {required int max, String? hint}) => TextField(
    key: Key(key),
    controller: c,
    maxLength: max,
    decoration: InputDecoration(isDense: true, counterText: '', hintText: hint),
  );

  Widget _failure(String card) {
    if (_error == null || _errorCard != card) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Text(
        _error!,
        key: const Key('onb-error'),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _action(String key, String label, VoidCallback onPressed) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: FilledButton(key: Key(key), onPressed: _sending ? null : onPressed, child: Text(label)),
  );

  Widget _partnerCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final muted = t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted);
    return V31Card(
      title: s['onbCreatePartner'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['onbPartnerHint'], style: muted),
          const SizedBox(height: ZSpace.sm),
          V31Labelled(s['onbPartnerName'], child: _field('partner-name', _partnerName, max: 120)),
          V31Labelled(s['onbSubject'], child: _field('partner-subject', _partnerSubject, max: 128)),
          _failure('partner'),
          if (_partner case final partner?)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: Text('${partner.name} · ${s['onbPartnerId']}: ${partner.id}', key: const Key('partner-created'), style: muted),
            ),
          _action('create-partner', s['onbCreatePartner'], _createPartner),
        ],
      ),
    );
  }

  Widget _specialistCard(Strings s) => V31Card(
    title: s['onbAddSpecialist'],
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The frame types a company number; companies have none, so the company is chosen from the real list.
          V31Labelled(
            s['onbPartnerId'],
            child: DropdownButtonFormField<String>(
              key: ValueKey('specialist-partner-$_partnerId-${_partners.length}'),
              initialValue: _partners.any((p) => p.id == _partnerId) ? _partnerId : null,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final p in _partners)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(p.name, key: Key('specialist-partner-${p.id}'), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                if (v != _partnerId) _added.clear();
                _partnerId = v;
              }),
            ),
          ),
          if (_partnersFailed)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(key: const Key('partners-retry'), onPressed: _loadPartners, child: Text(s['retry'])),
            ),
          V31Labelled(s['onbSpecialistName'], child: _field('specialist-name', _specName, max: 120)),
          V31Labelled(s['onbSubjectOptional'], child: _field('specialist-subject', _specSubject, max: 128, hint: s['onbSubjectHint'])),
          _failure('specialist'),
          for (final sp in _added)
            ListTile(
              key: Key('specialist-${sp.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(sp.linked ? Icons.link : Icons.link_off),
              title: Text(sp.name),
              subtitle: Text(sp.linked ? s['onbLinked'] : s['onbNotLinked']),
            ),
          _action('add-specialist', s['onbAddSpecialist'], _addSpecialist),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ShellPage(title: s['onboarding'], builder: (context, inShell) => _page(s, inShell));
  }

  Widget _page(Strings s, bool inShell) {
    return Scaffold(
      appBar: inShell ? null : AppBar(title: Text(s['onboarding'])),
      body: V31Surface(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(inShell ? ZSpace.lg : ZSpace.md),
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 720
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _partnerCard(s)),
                      const SizedBox(width: ZSpace.md),
                      Expanded(child: _specialistCard(s)),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _partnerCard(s),
                      const SizedBox(height: ZSpace.sm),
                      _specialistCard(s),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
