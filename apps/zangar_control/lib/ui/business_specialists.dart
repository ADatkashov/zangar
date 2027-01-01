import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/models.dart' show ControlApiException;
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import '../realtime/live.dart';
import '../shell/control_backends.dart';
import 'company_parts.dart';
import 'localization/people_loc.dart';
import 'paged_view.dart';
import 'people_table.dart';
import 'people_v31.dart';
import 'performance_screen.dart';
import 'restrictions/restrict_dialog.dart';
import 'specialist_history.dart';
import 'specialist_profile.dart';
import 'strings.dart';

/// Specialists of all companies inside the Business section (frame 127:246568).
class BusinessSpecialists extends StatefulWidget {
  const BusinessSpecialists({
    super.key,
    required this.partners,
    this.orders,
    this.query = '',
    this.linkFilter = false,
    this.rowKey = 'biz-specialist',
    this.topics = LiveTopics.business,
    this.header,
    this.error,
  });
  final PartnersApi partners;
  final ControlOrdersApi? orders;

  /// Text the list is narrowed by (name, company, phone, specialty).
  final String query;

  /// Adds the "linked account" filter, which the frame does not draw.
  final bool linkFilter;
  final String rowKey;
  final Set<String> topics;

  /// Section controls above the list; [reload] fetches it again. Hidden while a full-screen view is open.
  final Widget Function(BuildContext context, VoidCallback reload)? header;

  /// Replaces the generic load failure.
  final Widget Function(Object error, VoidCallback retry)? error;

  @override
  State<BusinessSpecialists> createState() => _BusinessSpecialistsState();
}

class _BusinessSpecialistsState extends State<BusinessSpecialists> {
  List<GlobalSpecialist>? _items;
  Object? _error;
  String _company = '';
  String _check = '';
  String _link = '';
  String? _selected;
  GlobalSpecialist? _historyFor;
  GlobalSpecialist? _ratingFor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await widget.partners.controlSpecialists();
      if (mounted) setState(() => _items = items);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) _items = null;
        _error = e;
      });
    }
  }

  Future<void> _refreshLive() => silently(widget.partners.controlSpecialists, (items) {
    if (mounted) setState(() => _items = items);
  });

  void _replace(GlobalSpecialist g) => setState(() {
    _items = [for (final x in _items!) x.id == g.id ? g : x];
  });

  Future<void> _open(GlobalSpecialist g) async {
    final result = await Navigator.of(context).push<SpecialistProfileExit>(
      MaterialPageRoute(
        settings: RouteSettings(name: 'dest:specialist:${g.id}'),
        builder: (_) => SpecialistProfileScreen(
          api: widget.partners,
          orders: widget.orders,
          profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
          initial: g,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _historyFor = result?.rating == false ? result?.person : null;
      _ratingFor = result?.rating == true ? result?.person : null;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: widget.topics, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final history = _historyFor;
    if (history != null && widget.orders != null) {
      return SpecialistHistory(specialist: history, api: widget.orders!, onBack: () => setState(() => _historyFor = null));
    }
    final rating = _ratingFor;
    if (rating != null && widget.partners is PerformanceApi) {
      return PerformanceScreen(
        api: widget.partners as PerformanceApi,
        id: rating.id,
        specialist: true,
        name: rating.name,
        subtitle: rating.partnerName,
        onBack: () => setState(() => _ratingFor = null),
        onProfile: () => _open(rating),
      );
    }
    final all = _items;
    if (all == null) {
      final body = _error == null
          ? const Padding(padding: EdgeInsets.all(24), child: ZSkeleton(height: 160))
          : widget.error?.call(_error!, _load) ?? LoadFailure(error: _error!, onRetry: _load);
      final header = widget.header;
      if (header == null) return body;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(context, _load),
          Expanded(child: body),
        ],
      );
    }
    return LayoutBuilder(builder: (context, bounds) => _content(context, all, bounds.maxWidth));
  }

  bool _found(GlobalSpecialist g) {
    final q = widget.query.trim().toLowerCase();
    return q.isEmpty ||
        '${g.name} ${g.partnerName} ${g.phone ?? ''} ${g.specialtyRu ?? ''} ${g.specialtyKk ?? ''} ${g.specialtyEn ?? ''}'
            .toLowerCase()
            .contains(q);
  }

  Widget _content(BuildContext context, List<GlobalSpecialist> all, double width) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final z = ZV31.of(context);
    final companies = {for (final x in all) x.partnerId: x.partnerName};
    final visible = [
      for (final x in all)
        if ((_company.isEmpty || x.partnerId == _company) &&
            (_check.isEmpty ||
                (_check == 'verified' && x.verified) ||
                (_check == 'unverified' && !x.verified) ||
                (_check == 'restricted' && x.restricted)) &&
            (_link.isEmpty || x.linked == (_link == 'linked')) &&
            _found(x))
          x,
    ];
    final panel = width >= sidePanelFrom;
    final selected = panel ? visible.where((x) => x.id == _selected).firstOrNull : null;
    final side = width >= 860 ? 24.0 : 12.0;
    final list = ListView(
      key: const Key('biz-specialists'),
      padding: EdgeInsets.fromLTRB(side, 0, selected == null ? side : 0, side),
      children: [
        if (widget.header != null) widget.header!(context, _load),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            PFilterChip(
              key: const Key('biz-specialists-company'),
              label: p['company'],
              value: _company,
              neutral: '',
              options: {'': p['all'], ...companies},
              onSelected: (v) => setState(() => _company = v),
            ),
            PFilterChip(
              key: const Key('biz-specialists-check'),
              label: p['check'],
              value: _check,
              neutral: '',
              options: {
                '': p['all'],
                'verified': s['spVerifiedYes'],
                'unverified': s['spVerifiedNo'],
                'restricted': s['spRestrictedYes'],
              },
              onSelected: (v) => setState(() => _check = v),
            ),
            if (widget.linkFilter)
              PFilterChip(
                key: const Key('sp-filter-link'),
                label: p['colLink'],
                value: _link,
                neutral: '',
                options: {'': p['all'], 'linked': s['spLinkedYes'], 'unlinked': s['spLinkedNo']},
                onSelected: (v) => setState(() => _link = v),
              ),
          ],
        ),
        const SizedBox(height: 4),
        PKpiRow(
          tiles: [
            PKpi(key: const Key('kpi-sp-total'), label: p['total'], value: '${all.length}'),
            PKpi(key: const Key('kpi-sp-linked'), label: s['spLinked'], value: '${all.where((x) => x.linked).length}'),
            PKpi(key: const Key('kpi-sp-verified'), label: s['spVerified'], value: '${all.where((x) => x.verified).length}'),
            PKpi(key: const Key('kpi-sp-unverified'), label: s['spUnverified'], value: '${all.where((x) => !x.verified).length}'),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          ZEmptyState(key: const Key('sp-empty'), title: s['spEmpty'])
        else
          PTable(
            minWidth: 720,
            columns: [
              pFlex(p['colSpecialist'], 3),
              pFlex(p['colCompany'], 2),
              pFlex(p['colCity'], 2),
              pFixed(p['colLink'], 140),
              pFixed(p['colCheck'], 160),
            ],
            rows: [
              for (final x in visible)
                () {
                  final specialty = x.specialty(s.lang) ?? '';
                  final link = PTag(
                    tone: x.linked ? PTone.success : PTone.neutral,
                    label: x.linked ? s['spLinkedYes'] : s['spLinkedNo'],
                  );
                  final check = PTag(
                    tone: x.restricted
                        ? PTone.danger
                        : x.verified
                        ? PTone.success
                        : PTone.warning,
                    label: x.restricted
                        ? s['spRestrictedYes']
                        : x.verified
                        ? s['spVerifiedYes']
                        : s['spVerifiedNo'],
                  );
                  return (
                    key: Key('${widget.rowKey}-${x.id}'),
                    onTap: panel ? () => setState(() => _selected = x.id) : () => _open(x),
                    selected: x.id == selected?.id,
                    cells: <Widget>[
                      PTitleCell(title: Text(x.name), caption: specialty.isEmpty ? null : specialty),
                      Text(x.partnerName),
                      Text(x.city ?? '—'),
                      link,
                      check,
                    ],
                    narrow: PNarrowRow(
                      title: Text(x.name),
                      lines: [if (specialty.isNotEmpty) specialty, x.partnerName],
                      trailing: Wrap(spacing: 8, runSpacing: 4, children: [link, check]),
                    ),
                  );
                }(),
            ],
          ),
        if (panel && selected == null && visible.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(p['selectSpecialist'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
      ],
    );
    if (selected == null) return list;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: list),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
          child: _SpecialistPanel(
            key: ValueKey(selected.id),
            api: widget.partners,
            specialist: selected,
            onChanged: _replace,
            onOpen: () => _open(selected),
            onHistory: widget.orders == null ? null : () => setState(() => _historyFor = selected),
          ),
        ),
      ],
    );
  }
}

class _SpecialistPanel extends StatefulWidget {
  const _SpecialistPanel({
    super.key,
    required this.api,
    required this.specialist,
    required this.onChanged,
    required this.onOpen,
    this.onHistory,
  });
  final VoidCallback? onHistory;
  final PartnersApi api;
  final GlobalSpecialist specialist;
  final ValueChanged<GlobalSpecialist> onChanged;
  final VoidCallback onOpen;

  @override
  State<_SpecialistPanel> createState() => _SpecialistPanelState();
}

class _SpecialistPanelState extends State<_SpecialistPanel> {
  late Future<List<ScheduleDay>> _schedule = widget.api.specialistSchedule(widget.specialist.id);
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, GlobalSpecialist next) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) widget.onChanged(next);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify(bool v) => _run(
    () => widget.api.setSpecialistVerified(widget.specialist.id, v),
    widget.specialist.copyWith(verified: v),
  );

  Future<void> _restrict(bool v) async {
    final s = Strings.of(context);
    final terms = await askSpecialistRestriction(
      context,
      restrict: v,
      title: s['specialistRestrict'],
      body: s['specialistRestrictBody'],
    );
    if (terms == null || !mounted) return;
    await _run(
      () => widget.api.setSpecialistRestricted(widget.specialist.id, v, terms),
      widget.specialist.copyWith(restricted: v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final g = widget.specialist;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final specialty = g.specialty(s.lang) ?? '';
    final writable = !_busy && AccessScope.can(context, Perm.catalogWrite);
    const days = ['wdMon', 'wdTue', 'wdWed', 'wdThu', 'wdFri', 'wdSat', 'wdSun'];
    Widget toggle(Key key, String title, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: ZV31Text.body.copyWith(color: z.ink)),
      value: value,
      onChanged: writable ? onChanged : null,
    );
    return PSidePanel(
      key: const Key('specialist-panel'),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.onHistory != null) ...[
            OutlinedButton.icon(
              key: const Key('specialist-history'),
              style: outlineButton(context),
              onPressed: widget.onHistory,
              icon: const Icon(Icons.history, size: 20),
              label: Text(s['spOrdersHistory']),
            ),
            const SizedBox(height: 4),
          ],
          TextButton(
            key: const Key('specialist-open'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
            onPressed: widget.onOpen,
            child: Text(p['openProfile']),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            PAvatar(name: g.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name, style: ZV31Text.title.copyWith(color: z.ink)),
                  Text([g.partnerName, if (specialty.isNotEmpty) specialty].join(' · '), style: muted),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if ((g.phone ?? '').isNotEmpty) PLine(p['phone'], g.phone!),
        if (g.rating != null)
          PLine(p['ratingLabel'], '${ratingText(s.lang, g.rating!)} · ${p['reviews']}: ${g.reviews}'),
        PLine(p['availability'], g.available ? p['available'] : p['unavailable']),
        const SizedBox(height: 8),
        Text(s['spSchedule'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        FutureBuilder<List<ScheduleDay>>(
          future: _schedule,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
            if (snapshot.hasError) {
              return LoadFailure(
                error: snapshot.error!,
                onRetry: () => setState(() {
                  _schedule = widget.api.specialistSchedule(g.id);
                }),
              );
            }
            final list = snapshot.data ?? const <ScheduleDay>[];
            if (list.isEmpty) return Text('—', style: muted);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final d in list) PLine(s[days[(d.weekday - 1).clamp(0, 6)]], '${d.start}–${d.end}')],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(p['checkSection'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        toggle(const Key('panel-verified'), s['spVerify'], g.verified, _verify),
        toggle(const Key('panel-restricted'), s['spRestrict'], g.restricted, _restrict),
        Text(s['specialistRestrictBody'], style: muted),
      ],
    );
  }
}
