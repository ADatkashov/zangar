import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_destination.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import '../specialists/specialist_profile_api.dart';
import 'specialist_profile_extra.dart';
import 'orders_screen.dart'
    show OrderDetailScreen, orderStatusKind, orderStatusLabel;
import 'specialist_list_views.dart';
import 'restrictions/restrict_dialog.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Result of leaving the profile through one of its drill-ins (rating or order history).
typedef SpecialistProfileExit = ({GlobalSpecialist person, bool rating});

/// Specialist profile (slots 028-029, 033-035; ref-025): hero card, company binding, verification and restriction
/// actions, order history and working schedule. Back pops with no result; "rating" / "history" pop with an exit so
/// the list opens the drill-in and returns here on Back.
/// Not in the contract and therefore not drawn: photo, e-mail, city, skills, document list, rating / order counters
/// in the hero, "last activity", edit and deactivate buttons.
class SpecialistProfileScreen extends StatefulWidget {
  const SpecialistProfileScreen({
    super.key,
    required this.api,
    required this.initial,
    this.orders,
    this.profileApi,
  });
  final SpecialistProfileApi? profileApi;
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final GlobalSpecialist initial;

  @override
  State<SpecialistProfileScreen> createState() =>
      _SpecialistProfileScreenState();
}

class _SpecialistProfileScreenState extends State<SpecialistProfileScreen> {
  late GlobalSpecialist _g = widget.initial;
  bool _busy = false;
  final _subject = TextEditingController();

  // Keep these reads scoped to the open specialist, independent of action rebuilds.
  late Future<List<ScheduleDay>> _schedule = widget.api.specialistSchedule(
    _g.id,
  );
  late Future<List<ControlOrder>> _history = _loadHistory();

  Future<List<ControlOrder>> _loadHistory() async {
    final orders = await widget.orders!.list(specialistId: _g.id);
    // Older servers can ignore the new parameter during rollout.
    return orders
        .where((order) => order.specialistId == _g.id)
        .take(8)
        .toList();
  }

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action,
    GlobalSpecialist Function() next,
  ) async {
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) setState(() => _g = next());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setVerified(bool v) => _run(
    () => widget.api.setSpecialistVerified(_g.id, v),
    () => _g.copyWith(verified: v),
  );

  Future<void> _setRestricted(bool v) async {
    final s = Strings.of(context);
    final terms = await askSpecialistRestriction(context,
        restrict: v, title: s['specialistRestrict'], body: s['specialistRestrictBody']);
    if (terms == null || !mounted) return;
    await _run(
      () => widget.api.setSpecialistRestricted(_g.id, v, terms),
      () => _g.copyWith(restricted: v),
    );
  }

  Future<void> _link() {
    final subject = _subject.text.trim();
    if (subject.isEmpty) return Future.value();
    return _run(
      () => widget.api.linkSpecialist(_g.partnerId, _g.id, subject),
      () => _g.copyWith(linked: true),
    );
  }

  Widget _hero(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final spec = _g.specialty(s.lang);
    return ZCard(
      key: const Key('sp-hero'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpecialistAvatar(name: _g.name, radius: 32),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _g.name,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (spec != null && spec.isNotEmpty)
                  Text(spec, style: t.bodyMedium?.copyWith(color: z.muted)),
                Text(
                  _g.partnerName,
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
                if ((_g.phone ?? '').isNotEmpty)
                  Text(_g.phone!, style: t.bodyMedium),
                const SizedBox(height: ZSpace.sm),
                Wrap(
                  spacing: ZSpace.xs,
                  runSpacing: ZSpace.xs,
                  children: [
                    SpecialistBadges(person: _g, showLink: false),
                    ZStatusBadge(
                      kind: _g.available
                          ? ZStatusKind.success
                          : ZStatusKind.neutral,
                      label:
                          '${s['spOnShift']}: ${_g.available ? s['mktActiveSt'] : s['mktInactiveSt']}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _company(Strings s) {
    final t = Theme.of(context).textTheme;
    return profileSection(context, s['spThCompany'], [
      Row(
        children: [
          Expanded(child: Text(_g.partnerName, style: t.titleSmall)),
          ZStatusBadge(
            kind: _g.linked ? ZStatusKind.confirmed : ZStatusKind.neutral,
            label: _g.linked ? s['spLinkedYes'] : s['spLinkedNo'],
          ),
        ],
      ),
      if (_g.createdAt != null)
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.xs),
          child: Text(
            '${s['spThCreated']}: ${formatWhen(s.lang, _g.createdAt!)}',
            style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ),
      if (!_g.linked && AccessScope.can(context, Perm.partnersManage)) ...[
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('sp-link-subject'),
          controller: _subject,
          inputFormatters: [LengthLimitingTextInputFormatter(128)],
          decoration: InputDecoration(
            labelText: s['spLinkSubject'],
            isDense: true,
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        FilledButton(
          key: const Key('sp-link-btn'),
          onPressed: _busy ? null : _link,
          child: Text(s['spLinkAction']),
        ),
      ],
    ]);
  }

  Widget _controls(Strings s) {
    return profileSection(context, s['spThVerified'], [
      SwitchListTile(
        key: Key('sp-verify-${_g.id}'),
        contentPadding: EdgeInsets.zero,
        title: Text(s['spVerify']),
        value: _g.verified,
        onChanged: _busy || !AccessScope.can(context, Perm.catalogWrite) ? null : _setVerified,
      ),
      SwitchListTile(
        key: Key('sp-restrict-${_g.id}'),
        contentPadding: EdgeInsets.zero,
        title: Text(s['spRestrict']),
        value: _g.restricted,
        onChanged: _busy || !AccessScope.can(context, Perm.catalogWrite) ? null : _setRestricted,
      ),
      if (widget.api is PerformanceApi)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('sp-performance'),
            onPressed: _busy
                ? null
                : () => Navigator.pop<SpecialistProfileExit>(context, (
                    person: _g,
                    rating: true,
                  )),
            icon: const Icon(Icons.star_outline),
            label: Text(s['perfTitle']),
          ),
        ),
    ]);
  }

  Widget _historyCard(Strings s) {
    return profileSection(context, s['spOrdersHistory'], [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('sp-open-history'),
          onPressed: () => Navigator.pop<SpecialistProfileExit>(context, (
            person: _g,
            rating: false,
          )),
          label: Text(s['spOrdersHistory']),
          icon: const Icon(Icons.history),
        ),
      ),
      FutureBuilder<List<ControlOrder>>(
        key: Key('sp-history-${_g.id}'),
        future: _history,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ZSkeleton(height: 40);
          }
          final history = snapshot.data;
          if (snapshot.hasError || history == null) {
            return profileFailure(context, 
              'sp-history-error',
              () => setState(() { _history = _loadHistory(); }),
            );
          }
          if (history.isEmpty) {
            return Text(
              s['ordersEmptyTitle'],
              key: const Key('sp-history-empty'),
              style: Theme.of(context).textTheme.bodySmall,
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final o in history)
                Padding(
                  key: Key('sp-history-order-${o.id}'),
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(settings: ControlDestination.orderRoute(o.id), builder: (_) => OrderDetailScreen(order: o, api: widget.orders!)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            o.orderNumber.isNotEmpty
                                ? '${o.orderNumber} · ${o.serviceTitle}'
                                : o.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Flexible(
                          child: ZStatusBadge(
                            kind: orderStatusKind(o.status),
                            label: orderStatusLabel(s, o.status),
                          ),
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
    ]);
  }

  Widget _scheduleCard(Strings s) {
    String wd(int w) => switch (w) {
      1 => s['wdMon'],
      2 => s['wdTue'],
      3 => s['wdWed'],
      4 => s['wdThu'],
      5 => s['wdFri'],
      6 => s['wdSat'],
      _ => s['wdSun'],
    };
    return profileSection(context, s['spSchedule'], [
      FutureBuilder<List<ScheduleDay>>(
        key: Key('sp-schedule-${_g.id}'),
        future: _schedule,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ZSkeleton(height: 40);
          }
          final days = snapshot.data;
          if (snapshot.hasError || days == null) {
            return profileFailure(context, 
              'sp-schedule-error',
              () => setState(() { _schedule = widget.api.specialistSchedule(_g.id); }),
            );
          }
          if (days.isEmpty) {
            return Text(
              s['spNoSchedule'],
              key: const Key('sp-schedule-empty'),
              style: Theme.of(context).textTheme.bodySmall,
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in days)
                Padding(
                  key: Key('sp-schedule-day-${d.weekday}'),
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          wd(d.weekday),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          '${d.start}–${d.end}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ]);
  }

  Future<void> _refreshLive() => Future.wait([
    silently(() => widget.api.specialistSchedule(_g.id), (days) {
      if (mounted) setState(() { _schedule = SynchronousFuture(days); });
    }),
    if (widget.orders != null)
      silently(_loadHistory, (orders) {
        if (mounted) setState(() { _history = SynchronousFuture(orders); });
      }),
  ]);

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.specialists, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final extra = widget.profileApi;
    final left = [if (extra != null) SpecialistProfileExtra(key: const Key('sp-extra'), api: extra, id: _g.id), if (widget.orders != null) _historyCard(s), _scheduleCard(s)];
    final right = [_company(s), _controls(s)];
    Widget stack(List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: ZSpace.md),
          items[i],
        ],
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ZSpace.sm,
                ZSpace.xs,
                ZSpace.md,
                0,
              ),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('sp-back'),
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        s['spFacts'],
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final twoColumns =
                            c.maxWidth >= 760 &&
                            MediaQuery.textScalerOf(context).scale(14) <= 20;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _hero(s),
                            const SizedBox(height: ZSpace.md),
                            if (twoColumns)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: stack(left)),
                                  const SizedBox(width: ZSpace.md),
                                  Expanded(child: stack(right)),
                                ],
                              )
                            else
                              stack([...right, ...left]),
                          ],
                        );
                      },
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
