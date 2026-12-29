import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/control_tabs.dart';
import '../ui/strings.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_audit_list.dart';
import 'beauty_kit.dart';
import 'beauty_salon_overview.dart';
import 'beauty_salons_screen.dart';
import 'beauty_theme.dart';

/// One salon: overview, its masters and services with suspend/restore, and (for auditors) the actions taken on it.
/// The API cannot edit a salon, and has no branches or portfolio, so those parts of the reference are absent.
class BeautySalonScreen extends StatefulWidget {
  const BeautySalonScreen({
    super.key,
    required this.api,
    required this.salonId,
    required this.canModerate,
    required this.canAudit,
    this.cities = const {},
  });
  final BeautyControlApi api;
  final String salonId;
  final bool canModerate;
  final bool canAudit;
  final Map<String, String> cities;

  @override
  State<BeautySalonScreen> createState() => _BeautySalonScreenState();
}

class _BeautySalonScreenState extends State<BeautySalonScreen> {
  String _tab = 'overview';
  int _version = 0;

  /// Suspends (reason required) or restores (reason optional) and reloads.
  Future<void> _moderate(BeautyModerated kind, String id, {required bool restore}) async {
    final s = Strings.of(context);
    final reason = await askReason(context,
        title: s[restore ? 'beautyRestoreTitle' : 'beautySuspendTitle'], required: !restore);
    if (reason == null || !mounted) return;
    final ok = await runBeauty(
      context,
      () => restore
          ? widget.api.restore(kind, id, reason: reason.isEmpty ? null : reason)
          : widget.api.suspend(kind, id, reason),
    );
    if (ok && mounted) setState(() => _version++);
  }

  Widget _action(BeautyModerated kind, String id, bool suspended) {
    final s = Strings.of(context);
    return OutlinedButton(
      key: Key('beauty-${suspended ? 'restore' : 'suspend'}-$id'),
      onPressed: () => _moderate(kind, id, restore: suspended),
      child: Text(s[suspended ? 'beautyRestore' : 'beautySuspend']),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['beautySalon'])),
      body: BeautyLoad<ControlSalonDetail>(
        version: _version,
        load: () => widget.api.salon(widget.salonId),
        builder: (context, data, _) {
          final salon = data.salon;
          final city = widget.cities[salon.city] ?? salon.city;
          final since = salon.createdAt;
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ZSpace.md,
                runSpacing: ZSpace.sm,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(salon.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(
                        [
                          city,
                          ?salon.address,
                          if (since != null) '${s['beautySince']} ${_date(since)}',
                        ].join(' · '),
                        style: mutedStyle(context),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: ZSpace.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      salonPill(s, salon),
                      OutlinedButton(
                        key: const Key('beauty-salon-appointments'),
                        onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
                          builder: (_) => BeautyTheme(
                            child: Scaffold(
                              appBar: AppBar(title: Text(salon.name)),
                              body: BeautyAppointmentsScreen(api: widget.api, salonId: salon.id),
                            ),
                          ),
                        )),
                        child: Text(s['beautyNavAppointments']),
                      ),
                      if (widget.canModerate) _action(BeautyModerated.partners, salon.id, salon.suspended),
                    ],
                  ),
                ],
              ),
              if (salon.suspended) _reason(context, salon.suspensionReason),
              const SizedBox(height: ZSpace.sm),
              UnderlineTabs(
                keyPrefix: 'beauty-tab-',
                selected: _tab,
                onSelect: (v) => setState(() => _tab = v),
                items: [
                  TabItem('overview', s['beautyTabOverview']),
                  TabItem('masters', s['beautyMasters'], count: data.specialists.length),
                  TabItem('services', s['beautyServices'], count: data.services.length),
                  if (widget.canAudit) TabItem('history', s['beautyTabHistory']),
                ],
              ),
              const SizedBox(height: ZSpace.md),
              switch (_tab) {
                'masters' => _masters(context, data),
                'services' => _services(context, data),
                'history' => BeautyAuditList(api: widget.api, targetType: 'partner', targetId: salon.id, embedded: true),
                _ => BeautySalonOverview(data: data, city: city),
              },
            ],
          );
        },
      ),
    );
  }

  Widget _reason(BuildContext context, String? reason) => Padding(
        padding: const EdgeInsets.only(top: ZSpace.sm),
        child: Text(
          '${Strings.of(context)['beautyReason']}: ${reason ?? '—'}',
          style: TextStyle(color: ZangarColors.of(context).danger),
        ),
      );

  Widget _people(List<Widget> rows) => rows.isEmpty
      ? Padding(
          padding: const EdgeInsets.all(ZSpace.lg),
          child: Text(Strings.of(context)['beautyNothing'], textAlign: TextAlign.center, style: mutedStyle(context)),
        )
      : ZCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(height: 1), row],
            ],
          ),
        );

  Widget _masters(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    return _people([
      for (final m in data.specialists)
        _Moderated(
          key: Key('beauty-master-${m.id}'),
          title: m.name,
          subtitle: [
            s[!m.active ? 'beautyOff' : (m.available ? 'beautyAccepting' : 'beautyNotAccepting')],
            s[m.linked ? 'beautyLinked' : 'beautyNotLinked'],
            if (m.suspended) '${s['beautyReason']}: ${m.reason ?? '—'}',
          ].join(' · '),
          suspended: m.suspended,
          action: widget.canModerate ? _action(BeautyModerated.specialists, m.id, m.suspended) : null,
        ),
    ]);
  }

  Widget _services(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    return _people([
      for (final v in data.services)
        _Moderated(
          key: Key('beauty-service-${v.id}'),
          title: v.title,
          subtitle: [
            '${v.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(v.price)}',
            '${v.minutes} ${s['beautyMinutes']}',
            if (!v.active) s['beautyOff'],
            if (v.suspended) '${s['beautyReason']}: ${v.reason ?? '—'}',
          ].join(' · '),
          suspended: v.suspended,
          action: widget.canModerate ? _action(BeautyModerated.services, v.id, v.suspended) : null,
        ),
    ]);
  }

  static String _date(DateTime d) => '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}.${d.year}';
}

class _Moderated extends StatelessWidget {
  const _Moderated({super.key, required this.title, required this.subtitle, required this.suspended, this.action});
  final String title;
  final String subtitle;
  final bool suspended;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        child: Row(
          children: [
            Expanded(child: TwoLine(title, subtitle, bold: true)),
            if (suspended) ...[
              BeautyPill(Strings.of(context)['beautyRestrictedOne'], ZStatusKind.danger),
              const SizedBox(width: ZSpace.sm),
            ],
            ?action,
          ],
        ),
      );
}
