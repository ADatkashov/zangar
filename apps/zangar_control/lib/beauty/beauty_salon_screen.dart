import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_audit_list.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';
import 'beauty_salon_overview.dart';
import 'beauty_salon_panel.dart';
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
    if (await moderateBeauty(context, widget.api, kind, id, restore: restore) && mounted) {
      setState(() => _version++);
    }
  }

  Widget _action(BuildContext context, BeautyModerated kind, String id, bool suspended) {
    final s = Strings.of(context);
    return TextButton(
      key: Key('beauty-${suspended ? 'restore' : 'suspend'}-$id'),
      style: suspended ? outlineButton(context) : dangerSoftButton(context),
      onPressed: () => _moderate(kind, id, restore: suspended),
      child: Text(s[suspended ? 'beautyRestore' : 'beautySuspend']),
    );
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) => BeautyLoad<ControlSalonDetail>(
        version: _version,
        load: () => widget.api.salon(widget.salonId),
        builder: (context, data, _) {
          final salon = data.salon;
          final city = widget.cities[salon.city] ?? salon.city;
          return Scaffold(
            appBar: AppBar(title: Text(salon.name)),
            body: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _head(context, data),
                if (salon.suspended) _reason(context, salon.suspensionReason),
                const SizedBox(height: 16),
                switch (_tab) {
                  'masters' => _masters(context, data),
                  'services' => _services(context, data),
                  'history' => BeautyAuditList(api: widget.api, targetType: 'partner', targetId: salon.id, embedded: true),
                  _ => BeautySalonOverview(data: data, city: city),
                },
              ],
            ),
          );
        },
      );

  /// The section chips, and the salon's state with its actions at the end.
  Widget _head(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    final salon = data.salon;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (id, label) in [
              ('overview', s['beautyTabOverview']),
              ('masters', s['beautyMasters']),
              ('services', s['beautyServices']),
              if (widget.canAudit) ('history', s['beautyTabHistory']),
            ])
              PChip(
                key: Key('beauty-tab-$id'),
                label: label,
                selected: _tab == id,
                onTap: () => setState(() => _tab = id),
              ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            salonTag(s, salon),
            OutlinedButton(
              key: const Key('beauty-salon-appointments'),
              style: outlineButton(context),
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
            if (widget.canModerate) _action(context, BeautyModerated.partners, salon.id, salon.suspended),
          ],
        ),
      ],
    );
  }

  Widget _reason(BuildContext context, String? reason) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '${Strings.of(context)['beautyReason']}: ${reason ?? '—'}',
          style: ZV31Text.body.copyWith(color: ZV31.of(context).dangerFg),
        ),
      );

  Widget _people(BuildContext context, List<Widget> rows) => rows.isEmpty
      ? Padding(
          padding: const EdgeInsets.all(24),
          child: Text(Strings.of(context)['beautyNothing'], textAlign: TextAlign.center, style: mutedStyle(context)),
        )
      : PCard(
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
    return _people(context, [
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
          action: widget.canModerate ? _action(context, BeautyModerated.specialists, m.id, m.suspended) : null,
        ),
    ]);
  }

  Widget _services(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    return _people(context, [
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
          action: widget.canModerate ? _action(context, BeautyModerated.services, v.id, v.suspended) : null,
        ),
    ]);
  }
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
              PTag(tone: PTone.danger, label: Strings.of(context)['beautyRestrictedOne']),
              const SizedBox(width: ZSpace.sm),
            ],
            ?action,
          ],
        ),
      );
}
