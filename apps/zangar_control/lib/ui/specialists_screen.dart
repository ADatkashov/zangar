import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../disputes/models.dart' show ControlApiException;
import '../partners/performance.dart';
import 'performance_screen.dart';
import 'access_denied_screen.dart';
import 'orders_screen.dart' show OrderDetailScreen, orderStatusKind, orderStatusLabel;
import 'strings.dart';
import 'specialist_history.dart';

/// Specialists section (slots 026, 028-029, 033-034): global list across all
/// partner tenants with search/link filters; a row opens the specialist dialog
/// with the existing verification, restriction and Pro-account linking actions.
/// Not faked: the onboarding-applications queue (slot 027 — specialists are
/// created by partners, there is no application entity/endpoint), specialist
/// services (032), and
/// availability control (035 — Pro self-service).
class SpecialistsScreen extends StatefulWidget {
  const SpecialistsScreen({super.key, required this.api, this.orders, this.onGoHome, this.onGoSettings});
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<SpecialistsScreen> createState() => _SpecialistsScreenState();
}

class _SpecialistsScreenState extends State<SpecialistsScreen> {
  List<GlobalSpecialist>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  int _linkFilter = 0; // 0 all, 1 linked, 2 unlinked
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.controlSpecialists();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  bool _matches(GlobalSpecialist g) {
    if (_linkFilter == 1 && !g.linked) return false;
    if (_linkFilter == 2 && g.linked) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${g.name} ${g.partnerName} ${g.phone ?? ''} ${g.specialtyRu ?? ''} ${g.specialtyKk ?? ''} ${g.specialtyEn ?? ''}'.toLowerCase().contains(q);
  }

  GlobalSpecialist? _historyFor;
  GlobalSpecialist? _performanceFor;

  Future<void> _showFacts(GlobalSpecialist g) async {
    final result = await Navigator.of(context).push<({GlobalSpecialist person, bool rating})>(
      MaterialPageRoute(builder: (_) => _SpecialistDialog(api: widget.api, orders: widget.orders, initial: g)),
    );
    if (!mounted) return;
    setState(() {
      _historyFor = result?.rating == false ? result?.person : null;
      _performanceFor = result?.rating == true ? result?.person : null;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final person = _performanceFor;
    if (person != null) {
      return PerformanceScreen(
        api: widget.api as PerformanceApi, id: person.id, specialist: true,
        name: person.name, subtitle: person.partnerName,
        onBack: () => setState(() => _performanceFor = null),
        onProfile: () => _showFacts(person),
      );
    }
    final specialist = _historyFor;
    if (specialist != null && widget.orders != null) {
      return SpecialistHistory(
        specialist: specialist,
        api: widget.orders!,
        onBack: () => setState(() => _historyFor = null),
      );
    }
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final visible = [for (final g in all ?? const <GlobalSpecialist>[]) if (_matches(g)) g];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (MediaQuery.sizeOf(context).width >= 900) Text(s['tabSpecialists'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['spSubtitle'], key: const Key('sp-subtitle'), maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('sp-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 72)),
                    ],
                  )
                : (_error != null && all == null)
                    ? _errorBody(s)
                    : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('sp-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _listBody(Strings s, List<GlobalSpecialist> all, List<GlobalSpecialist> visible) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Row(
            children: [
              _kpi('kpi-sp-total', s['spTotal'], '${all.length}', Icons.badge_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-sp-linked', s['spLinked'], '${all.where((g) => g.linked).length}', Icons.link, const Color(0xFF2FA46E)),
              _kpi('kpi-sp-unverified', s['spUnverified'], '${all.where((g) => !g.verified).length}', Icons.fact_check_outlined, const Color(0xFFF59E0B)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: TextField(
            key: const Key('sp-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(hintText: s['spSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _chip('sp-filter-all', s['spAll'], _linkFilter == 0, () => setState(() => _linkFilter = 0)),
              _chip('sp-filter-linked', s['spLinkedYes'], _linkFilter == 1, () => setState(() => _linkFilter = 1)),
              _chip('sp-filter-unlinked', s['spLinkedNo'], _linkFilter == 2, () => setState(() => _linkFilter = 2)),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(key: const Key('sp-empty'), title: s['spEmpty'])
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide ? _table(s, visible) : _cards(s, visible);
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
          child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('sp-shown'), style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 220,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first.substring(0, 1) + (parts.length > 1 ? parts[1].substring(0, 1) : '')).toUpperCase();
  }

  Widget _badges(Strings s, GlobalSpecialist g) {
    return Wrap(
      spacing: ZSpace.xs,
      runSpacing: ZSpace.xs,
      children: [
        ZStatusBadge(
          kind: g.linked ? ZStatusKind.confirmed : ZStatusKind.neutral,
          label: g.linked ? s['spLinkedYes'] : s['spLinkedNo'],
        ),
        ZStatusBadge(
          kind: g.verified ? ZStatusKind.success : ZStatusKind.neutral,
          label: g.verified ? s['spVerifiedYes'] : s['spVerifiedNo'],
        ),
        if (g.restricted) ZStatusBadge(kind: ZStatusKind.danger, label: s['spRestrictedYes']),
      ],
    );
  }

  Widget _cards(Strings s, List<GlobalSpecialist> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('sp-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final g = items[i];
        final spec = g.specialty(s.lang);
        return ZCard(
          key: Key('specialist-${g.id}'),
          onTap: () => _showFacts(g),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: const Color(0xFF7939E4).withValues(alpha: 0.14),
                    child: Text(_initials(g.name), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF7939E4))),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.name, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          [g.partnerName, if (spec != null && spec.isNotEmpty) spec].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(alignment: Alignment.centerRight, child: _badges(s, g)),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<GlobalSpecialist> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('sp-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['spThSpecialist'], 26),
              head(s['spThCompany'], 18),
              head(s['spThSpecialty'], 16),
              head(s['spThLink'], 14),
              head(s['spThVerified'], 16),
              head(s['spThCreated'], 14),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final g in items)
          InkWell(
            key: Key('specialist-${g.id}'),
            onTap: () => _showFacts(g),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 26,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: const Color(0xFF7939E4).withValues(alpha: 0.14),
                          child: Text(_initials(g.name), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF7939E4))),
                        ),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                              if ((g.phone ?? '').isNotEmpty)
                                Text(g.phone!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(g.partnerName, 18),
                  cell(g.specialty(s.lang) ?? '—', 16),
                  Expanded(
                    flex: 14,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: g.linked ? ZStatusKind.confirmed : ZStatusKind.neutral,
                        label: g.linked ? s['spLinkedYes'] : s['spLinkedNo'],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: ZSpace.xs,
                        runSpacing: ZSpace.xs,
                        children: [
                          ZStatusBadge(
                            kind: g.verified ? ZStatusKind.success : ZStatusKind.neutral,
                            label: g.verified ? s['spVerifiedYes'] : s['spVerifiedNo'],
                          ),
                          if (g.restricted) ZStatusBadge(kind: ZStatusKind.danger, label: s['spRestrictedYes']),
                        ],
                      ),
                    ),
                  ),
                  cell(g.createdAt == null ? '—' : formatWhen(s.lang, g.createdAt!), 14),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}

class _SpecialistDialog extends StatefulWidget {
  const _SpecialistDialog({required this.api, required this.initial, this.orders});
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final GlobalSpecialist initial;

  @override
  State<_SpecialistDialog> createState() => _SpecialistDialogState();
}

class _SpecialistDialogState extends State<_SpecialistDialog> {
  late GlobalSpecialist _g = widget.initial;
  bool _busy = false;
  final _subject = TextEditingController();

  // Keep these reads scoped to the open specialist, independent of action rebuilds.
  late Future<List<ScheduleDay>> _schedule = widget.api.specialistSchedule(_g.id);
  late Future<List<ControlOrder>> _history = _loadHistory();

  Future<List<ControlOrder>> _loadHistory() async {
    final orders = await widget.orders!.list(specialistId: _g.id);
    // Older servers can ignore the new parameter during rollout.
    return orders.where((order) => order.specialistId == _g.id).take(8).toList();
  }

  Widget _failure(String key, VoidCallback retry) {
    final s = Strings.of(context);
    return Column(children: [
      Text(s['dirFailed'], key: Key(key), style: Theme.of(context).textTheme.bodySmall),
      TextButton(onPressed: retry, child: Text(s['retry'])),
    ]);
  }

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  Future<void> _setVerified(bool v) async {
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await widget.api.setSpecialistVerified(_g.id, v);
      if (mounted) setState(() => _g = _g.copyWith(verified: v));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRestricted(bool v) async {
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await widget.api.setSpecialistRestricted(_g.id, v);
      if (mounted) setState(() => _g = _g.copyWith(restricted: v));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _link() async {
    final s = Strings.of(context);
    final subject = _subject.text.trim();
    if (subject.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.api.linkSpecialist(_g.partnerId, _g.id, subject);
      if (mounted) setState(() => _g = _g.copyWith(linked: true));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _factRow(String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
          Flexible(fit: FlexFit.tight, child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final spec = _g.specialty(s.lang);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, 0),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('sp-back'),
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(child: Text(s['spFacts'], style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: ZCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_g.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: ZSpace.sm),
              _factRow(s['spThCompany'], _g.partnerName),
              if (spec != null && spec.isNotEmpty) _factRow(s['spThSpecialty'], spec),
              if ((_g.phone ?? '').isNotEmpty) _factRow(s['spThPhone'], _g.phone!),
              _factRow(s['spOnShift'], _g.available ? s['mktActiveSt'] : s['mktInactiveSt']),
              if (_g.createdAt != null) _factRow(s['spThCreated'], formatWhen(s.lang, _g.createdAt!)),
              const Divider(height: 18),
              SwitchListTile(
                key: Key('sp-verify-${_g.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(s['spVerify']),
                value: _g.verified,
                onChanged: _busy ? null : _setVerified,
              ),
              SwitchListTile(
                key: Key('sp-restrict-${_g.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(s['spRestrict']),
                value: _g.restricted,
                onChanged: _busy ? null : _setRestricted,
              ),
              if (widget.api is PerformanceApi)
                TextButton.icon(
                  key: const Key('sp-performance'),
                  onPressed: _busy ? null : () => Navigator.pop(context, (person: _g, rating: true)),
                  icon: const Icon(Icons.star_outline), label: Text(s['perfTitle']),
                ),
              if (widget.orders != null) ...[
                const Divider(height: 18),
                TextButton.icon(
                  key: const Key('sp-open-history'),
                  onPressed: () => Navigator.pop(context, (person: _g, rating: false)),
                  label: Text(s['spOrdersHistory']),
                  icon: const Icon(Icons.history),
                ),
                const SizedBox(height: ZSpace.xs),
                FutureBuilder<List<ControlOrder>>(
                  key: Key('sp-history-${_g.id}'),
                  future: _history,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
                    final history = snapshot.data;
                    if (snapshot.hasError || history == null) {
                      return _failure('sp-history-error', () => setState(() => _history = _loadHistory()));
                    }
                    if (history.isEmpty) {
                      return Text(s['ordersEmptyTitle'], key: const Key('sp-history-empty'), style: Theme.of(context).textTheme.bodySmall);
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final o in history)
                          Padding(
                            key: Key('sp-history-order-${o.id}'),
                            padding: const EdgeInsets.only(bottom: 4),
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => OrderDetailScreen(order: o, api: widget.orders!),
                              )),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      o.orderNumber.isNotEmpty ? '${o.orderNumber} · ${o.serviceTitle}' : o.serviceTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Flexible(
                                    child: ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                                  ),
                                  const Icon(Icons.chevron_right, size: 18),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
              const Divider(height: 18),
              Text(s['spSchedule'], style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: ZSpace.xs),
              FutureBuilder<List<ScheduleDay>>(
                key: Key('sp-schedule-${_g.id}'),
                future: _schedule,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
                  final days = snapshot.data;
                  if (snapshot.hasError || days == null) {
                    return _failure('sp-schedule-error', () => setState(() => _schedule = widget.api.specialistSchedule(_g.id)));
                  }
                  if (days.isEmpty) {
                    return Text(s['spNoSchedule'], key: const Key('sp-schedule-empty'), style: Theme.of(context).textTheme.bodySmall);
                  }
                  String wd(int w) => switch (w) {
                        1 => s['wdMon'],
                        2 => s['wdTue'],
                        3 => s['wdWed'],
                        4 => s['wdThu'],
                        5 => s['wdFri'],
                        6 => s['wdSat'],
                        _ => s['wdSun'],
                      };
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final d in days)
                        Padding(
                          key: Key('sp-schedule-day-${d.weekday}'),
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(child: Text(wd(d.weekday), style: Theme.of(context).textTheme.bodyMedium)),
                              Flexible(child: Text('${d.start}–${d.end}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (!_g.linked) ...[
                const SizedBox(height: ZSpace.sm),
                TextField(
                  key: const Key('sp-link-subject'),
                  controller: _subject,
                  decoration: InputDecoration(labelText: s['spLinkSubject'], isDense: true),
                ),
                const SizedBox(height: ZSpace.sm),
                FilledButton(
                  key: const Key('sp-link-btn'),
                  onPressed: _busy ? null : _link,
                  child: Text(s['spLinkAction']),
                ),
              ],
            ],
          ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
