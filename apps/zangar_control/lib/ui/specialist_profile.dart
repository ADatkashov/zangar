import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../specialists/specialist_profile_api.dart';
import '../shell/shell_page.dart';
import 'company_parts.dart';
import 'form_page.dart';
import 'localization/people_loc.dart';
import 'localization/wire_strings.dart';
import 'people_v31.dart';
import 'restrictions/restrict_dialog.dart';
import 'settings/v31_parts.dart' show V31TabChip;
import 'specialist_profile_extra.dart';
import 'specialist_schedule_rows.dart';
import 'specialist_history.dart';
import 'specialist_services_view.dart';
import '../specialists/specialist_requests_api.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// The tabs of a specialist profile.
enum SpecialistTab { profile, services, history }

/// Specialist profile (frames 127:252221 wide, 127:252098 phone) with its «Services» (127:249151) and «Order history»
/// (127:249188) tabs. On a wide shell the top bar names it.
class SpecialistProfileScreen extends StatefulWidget {
  const SpecialistProfileScreen({
    super.key,
    required this.api,
    required this.initial,
    this.orders,
    this.profileApi,
    this.servicesApi,
    this.tab = SpecialistTab.profile,
  });
  final SpecialistTab tab;
  final SpecialistRequestsApi? servicesApi;
  final SpecialistProfileApi? profileApi;
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final GlobalSpecialist initial;

  @override
  State<SpecialistProfileScreen> createState() => _SpecialistProfileScreenState();
}

class _SpecialistProfileScreenState extends State<SpecialistProfileScreen> {
  late GlobalSpecialist _g = widget.initial;
  bool _busy = false;
  late SpecialistTab _tab = widget.tab;
  final _subject = TextEditingController();
  late Future<List<ScheduleDay>> _schedule = widget.api.specialistSchedule(_g.id);
  late Future<SpecialistProfile>? _profile = widget.profileApi?.profile(_g.id);

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  void _reloadProfile() => setState(() {
    _profile = widget.profileApi?.profile(_g.id);
  });

  Future<void> _run(Future<void> Function() action, VoidCallback done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) setState(done);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRestricted(bool v) async {
    final s = Strings.of(context);
    final terms = await askSpecialistRestriction(context, restrict: v, title: s['specialistRestrict'], body: s['specialistRestrictBody']);
    if (terms == null || !mounted) return;
    await _run(() => widget.api.setSpecialistRestricted(_g.id, v, terms), () => _g = _g.copyWith(restricted: v));
  }

  Future<void> _link() async {
    final subject = _subject.text.trim();
    if (subject.isEmpty) return;
    await _run(() => widget.api.linkSpecialist(_g.partnerId, _g.id, subject), () => _g = _g.copyWith(linked: true));
  }

  Future<void> _edit(SpecialistProfile p) async {
    final saved = await pushFormPage(context, SpecialistEditForm(api: widget.profileApi!, profile: p));
    if (saved == true && mounted) _reloadProfile();
  }

  Future<void> _toggleActive(SpecialistProfile p) async {
    final w = WireStrings.of(context);
    final action = p.active ? w['spfDeactivate'] : w['spfActivate'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.active ? w['spfDeactivateTitle'] : w['spfActivateTitle']),
        content: Text(p.name),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(w['cancel'])),
          FilledButton(key: const Key('spf-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(action)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    SpecialistProfile? next;
    await _run(() async => next = await widget.profileApi!.setActive(_g.id, active: !p.active), () => _profile = SynchronousFuture(next!));
  }

  Future<void> _refreshLive() => Future.wait([
    silently(() => widget.api.specialistSchedule(_g.id), (days) {
      if (mounted) {
        setState(() { _schedule = SynchronousFuture(days); });
      }
    }),
    if (widget.profileApi case final api?)
      silently(() => api.profile(_g.id), (p) {
        if (mounted && !_busy) {
          setState(() { _profile = SynchronousFuture(p); });
        }
      }),
  ]);

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.specialists,
    onRefresh: _refreshLive,
    child: PeopleTheme(builder: _screen),
  );

  Widget _screen(BuildContext context) => FutureBuilder<SpecialistProfile>(
    future: _profile,
    builder: (context, snapshot) =>
        ShellPage(title: snapshot.data?.name ?? _g.name, backKey: const Key('sp-back'), builder: (context, inShell) => _page(context, snapshot, inShell)),
  );

  Widget _page(BuildContext context, AsyncSnapshot<SpecialistProfile> snapshot, bool inShell) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    final profile = snapshot.data;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!inShell) _bar(context, profile?.name ?? _g.name, phone),
            Expanded(
              child: SingleChildScrollView(
                key: const Key('sp-scroll'),
                padding: EdgeInsets.all(phone ? ZSpace.md : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (snapshot.hasError)
                      Row(
                        key: const Key('spf-error'),
                        children: [
                          Expanded(child: Text(wireErrorText(context, snapshot.error!))),
                          TextButton(onPressed: _reloadProfile, child: Text(WireStrings.of(context)['retry'])),
                        ],
                      ),
                    if (_tab == SpecialistTab.services)
                      ..._tabBody(context, profile, SpecialistServicesView(api: widget.servicesApi!, specialistId: _g.id))
                    else if (_tab == SpecialistTab.history)
                      ..._tabBody(context, profile, SpecialistHistory(specialist: _g, api: widget.orders!))
                    else
                      ...phone ? _phone(context, profile) : _wide(context, profile),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The page's own header, where no top bar names it.
  Widget _bar(BuildContext context, String name, bool phone) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
    child: Row(
      children: [
        IconButton(
          key: const Key('sp-back'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const ZV31Icon(ZV31Glyph.arrowLeft),
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              name,
              textAlign: phone ? TextAlign.center : TextAlign.start,
              style: ZV31Text.title.copyWith(color: ZV31.of(context).ink),
            ),
          ),
        ),
        if (phone) const SizedBox(width: 48),
      ],
    ),
  );

  /// «Services» and «Order history»: the tabs with the specialist's state above the list.
  List<Widget> _tabBody(BuildContext context, SpecialistProfile? p, Widget body) => [
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        _chips(context),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [..._tags(context, p), ?_restrict(context)]),
      ],
    ),
    const SizedBox(height: ZSpace.md),
    body,
  ];

  Widget _chips(BuildContext context) {
    final w = WireStrings.of(context);
    final phone = MediaQuery.sizeOf(context).width < 600;
    Widget chip(Key key, String label, SpecialistTab tab) => V31TabChip(key: key, label: label, selected: _tab == tab, onTap: () => setState(() => _tab = tab));
    return Wrap(
      spacing: 8,
      children: [
        chip(const Key('sp-tab-profile'), w['spfTabProfile'], SpecialistTab.profile),
        if (widget.servicesApi != null) chip(const Key('sp-tab-services'), w['spfTabServices'], SpecialistTab.services),
        if (widget.orders != null)
          chip(const Key('sp-open-history'), phone ? w['spfTabHistory'] : Strings.of(context)['spOrdersHistory'], SpecialistTab.history),
      ],
    );
  }

  List<Widget> _tags(BuildContext context, SpecialistProfile? p) {
    final w = WireStrings.of(context);
    final (tone, label) = specialistCheck(Strings.of(context), PeopleStrings.of(context), verified: _g.verified, restricted: _g.restricted);
    return [PTag(tone: tone, label: label), if (p != null && !p.active) PTag(tone: PTone.neutral, label: w['spfInactive'])];
  }

  bool get _mayWrite => AccessScope.can(context, Perm.catalogWrite);

  Widget? _restrict(BuildContext context) => !_mayWrite
      ? null
      : FilledButton(
          key: Key('sp-restrict-${_g.id}'),
          style: dangerSoftButton(context),
          onPressed: _busy ? null : () => _setRestricted(!_g.restricted),
          child: Text(WireStrings.of(context)[_g.restricted ? 'spfUnrestrict' : 'spfRestrict']),
        );

  /// The frames draw a checked specialist only; one still waiting keeps the action the queue needs.
  Widget? _verify(BuildContext context) => !_mayWrite || _g.verified
      ? null
      : FilledButton(
          key: Key('sp-verify-${_g.id}'),
          onPressed: _busy ? null : () => _run(() => widget.api.setSpecialistVerified(_g.id, true), () => _g = _g.copyWith(verified: true)),
          child: Text(Strings.of(context)['specialistVerify']),
        );

  List<Widget> _linkForm(BuildContext context) {
    if (_g.linked || !AccessScope.can(context, Perm.partnersManage)) return const [];
    final s = Strings.of(context);
    return [
      const SizedBox(height: ZSpace.sm),
      TextField(
        key: const Key('sp-link-subject'),
        controller: _subject,
        inputFormatters: [LengthLimitingTextInputFormatter(128)],
        decoration: InputDecoration(labelText: s['spLinkSubject']),
      ),
      const SizedBox(height: ZSpace.sm),
      OutlinedButton(key: const Key('sp-link-btn'), style: outlineButton(context), onPressed: _busy ? null : _link, child: Text(s['spLinkAction'])),
    ];
  }

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: Semantics(
      header: true,
      child: Text(text, style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
    ),
  );

  String _rating(WireStrings w, SpecialistProfile? p) {
    final rating = p?.rating ?? _g.rating;
    if (rating == null) return '—';
    return '${ratingText(w.lang, rating)} · ${p?.reviews ?? _g.reviews} ${w['spfReviews']}';
  }

  String _account(WireStrings w) => w[_g.linked ? 'spfLinked' : 'spfNotLinked'];

  List<Widget> _phone(BuildContext context, SpecialistProfile? p) {
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    return [
      Row(
        key: const Key('sp-hero'),
        children: [
          Expanded(
            child: Text(_g.partnerName, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          ),
          Wrap(spacing: 8, children: _tags(context, p)),
        ],
      ),
      const SizedBox(height: ZSpace.sm),
      _chips(context),
      const SizedBox(height: ZSpace.sm),
      PLine(PeopleStrings.of(context)['ratingLabel'], _rating(w, p)),
      if (p != null) PLine(w['spfCompletedOrders'], '${p.completed}', key: const Key('spf-completed')),
      PLine(w['spfAccount'], _account(w)),
      PLine(w['spfRestrictions'], w[_g.restricted ? 'spfSome' : 'spfNone']),
      _title(context, w['spfSchedule']),
      SpecialistScheduleRows(id: _g.id, days: _schedule, onRetry: _reloadSchedule),
      ..._linkForm(context),
      if (_verify(context) case final button?) ...[const SizedBox(height: ZSpace.sm), button],
      if (_restrict(context) case final button?) ...[const SizedBox(height: ZSpace.sm), button],
    ];
  }

  void _reloadSchedule() => setState(() {
    _schedule = widget.api.specialistSchedule(_g.id);
  });

  List<Widget> _wide(BuildContext context, SpecialistProfile? p) {
    final w = WireStrings.of(context);
    final s = Strings.of(context);
    final edit = p == null || !_mayWrite
        ? const <Widget>[]
        : [OutlinedButton(key: const Key('spf-edit'), style: outlineButton(context), onPressed: _busy ? null : () => _edit(p), child: Text(w['spfEdit']))];
    final active = p == null || !_mayWrite
        ? const <Widget>[]
        : [
            FilledButton(
              key: const Key('spf-active'),
              style: p.active ? dangerSoftButton(context) : null,
              onPressed: _busy ? null : () => _toggleActive(p),
              child: Text(w[p.active ? 'spfDeactivate' : 'spfActivate']),
            ),
          ];
    final facts = PCard(
      key: const Key('spf-details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(w['spfTabProfile'], style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
          PLine(w['spfName'], p?.name ?? _g.name),
          PLine(s['spThCompany'], _g.partnerName),
          PLine(w['spfSpecialty'], p?.specialty(w.lang) ?? _g.specialty(w.lang) ?? '—'),
          if (p != null) PLine(w['spfExperience'], p.experienceYears == null ? '—' : '${p.experienceYears}'),
          PLine(w['spfAccount'], _account(w)),
          ..._linkForm(context),
          _title(context, w['spfCounters']),
          if (p != null) ...[
            PLine(w['spfOrders'], '${p.orders}', key: const Key('spf-orders')),
            PLine(w['spfCompleted'], '${p.completed}', key: const Key('spf-completed')),
            PLine(w['spfCancelled'], '${p.cancelled}', key: const Key('spf-cancelled')),
          ],
          PLine(PeopleStrings.of(context)['ratingLabel'], _rating(w, p), key: const Key('spf-rating')),
        ],
      ),
    );
    final side = PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(w['spfSchedule'], style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
          SpecialistScheduleRows(id: _g.id, days: _schedule, onRetry: _reloadSchedule),
          if (p != null) ...[_title(context, w['spfDocuments']), SpecialistDocumentRows(documents: p.documents)],
        ],
      ),
    );
    return [
      Wrap(
        key: const Key('sp-hero'),
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          _chips(context),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [..._tags(context, p), ?_verify(context), ...edit, ?_restrict(context), ...active],
          ),
        ],
      ),
      const SizedBox(height: ZSpace.md),
      LayoutBuilder(
        builder: (context, box) => box.maxWidth < 760 || MediaQuery.textScalerOf(context).scale(14) > 20
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [facts, const SizedBox(height: 16), side])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: facts),
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: side),
                ],
              ),
      ),
    ];
  }
}
