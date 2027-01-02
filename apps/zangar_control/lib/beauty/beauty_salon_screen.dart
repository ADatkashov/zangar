import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/shell_page.dart';
import '../ui/amount_format.dart';
import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_audit_list.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';
import 'beauty_salon_overview.dart';
import 'beauty_salon_panel.dart';

/// One salon: overview, its masters and services with suspend/restore, and (for auditors) the actions taken on it
/// (V3.1 127:247831, 127:247936, 127:247980, 127:248036; phone 127:252200, which has no history).
/// The API cannot edit a salon, and has no branches or portfolio.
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
  Future<void> _moderate(BeautyModerated kind, String id, String name, {required bool restore}) async {
    if (await moderateBeauty(context, widget.api, kind, id, name: name, restore: restore) && mounted) {
      setState(() => _version++);
    }
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) => BeautyLoad<ControlSalonDetail>(
        version: _version,
        load: () => widget.api.salon(widget.salonId),
        builder: (context, data, _) => ShellPage(
          title: data.salon.name,
          builder: (context, inShell) => Scaffold(
            appBar: inShell ? null : AppBar(title: Text(data.salon.name)),
            body: LayoutBuilder(
              builder: (context, bounds) => bounds.maxWidth < 600 ? _phone(context, data) : _wide(context, data),
            ),
          ),
        ),
      );

  Widget _wide(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    final salon = data.salon;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            _chips(context, history: widget.canAudit),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [salonTag(s, salon), if (widget.canModerate) _salonAction(context, data)],
            ),
          ],
        ),
        const SizedBox(height: 16),
        switch (_tab) {
          'masters' => _masters(context, data),
          'services' => _services(context, data),
          'history' => BeautyAuditHistory(api: widget.api, salon: data),
          _ => BeautySalonOverview(data: data, city: widget.cities[salon.city] ?? salon.city),
        },
      ],
    );
  }

  Widget _phone(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final salon = data.salon;
    final tab = _tab == 'history' ? 'overview' : _tab;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.cities[salon.city] ?? salon.city} · ${s['beautyInactiveShort']}',
                style: ZV31Text.caption.copyWith(color: z.inkMuted),
              ),
            ),
            const SizedBox(width: 8),
            salonTag(s, salon),
          ],
        ),
        const SizedBox(height: 8),
        _chips(context, history: false),
        const SizedBox(height: 8),
        if (tab == 'masters')
          _masters(context, data)
        else if (tab == 'services')
          _services(context, data)
        else ...[
          PLine(s['beautyAddress'], salon.address ?? '—'),
          PLine(s['beautyAllAppointments'], groupAmount(data.appointments)),
          PLine(s['beautyRating'], ratingLine(s, data)),
          PLine(s['beautyAccepting'], acceptingOf(s, data)),
          PLine(s['beautyHoursShort'], beautyHours(s, data, CityTime.now().weekday)),
        ],
        if (widget.canModerate) ...[const SizedBox(height: 8), _salonAction(context, data)],
      ],
    );
  }

  Widget _chips(BuildContext context, {required bool history}) {
    final s = Strings.of(context);
    return Wrap(
      spacing: 8,
      children: [
        for (final (id, label) in [
          ('overview', s['beautyTabOverview']),
          ('masters', s['beautyMasters']),
          ('services', s['beautyServices']),
          if (history) ('history', s['beautyTabHistory']),
        ])
          PChip(key: Key('beauty-tab-$id'), label: label, selected: _tab == id, onTap: () => setState(() => _tab = id)),
      ],
    );
  }

  Widget _salonAction(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    final salon = data.salon;
    return TextButton(
      key: Key('beauty-${salon.suspended ? 'restore' : 'suspend'}-${salon.id}'),
      style: salon.suspended ? outlineButton(context) : dangerSoftButton(context),
      onPressed: () => _moderate(BeautyModerated.partners, salon.id, salon.name, restore: salon.suspended),
      child: Text(s[salon.suspended ? 'beautyRestore' : 'beautySuspend']),
    );
  }

  /// The plain text action of a table row.
  Widget _rowAction(BuildContext context, BeautyModerated kind, String id, String name, bool suspended) {
    final s = Strings.of(context);
    return TextButton(
      key: Key('beauty-${suspended ? 'restore' : 'suspend'}-$id'),
      style: TextButton.styleFrom(foregroundColor: ZV31.of(context).ink, padding: EdgeInsets.zero, minimumSize: const Size(48, 48), textStyle: ZV31Text.body),
      onPressed: () => _moderate(kind, id, name, restore: suspended),
      child: Text(s[suspended ? 'beautyRestore' : 'beautySuspend']),
    );
  }

  Widget _empty(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          Strings.of(context)['beautyNothing'],
          textAlign: TextAlign.center,
          style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted),
        ),
      );

  PRow _row(BuildContext context, {required Key key, required List<Widget> cells, required List<String> lines, required Widget tag, Widget? action}) =>
      (
        key: key,
        onTap: null,
        selected: false,
        cells: [...cells, tag, ?action],
        narrow: PNarrowRow(
          title: cells.first,
          lines: lines,
          trailing: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [tag, ?action]),
        ),
      );

  Widget _masters(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    if (data.specialists.isEmpty) return _empty(context);
    return PTable(
      columns: [
        pFlex(s['beautyMaster'], 4),
        pFlex(s['beautyColAccount'], 2),
        pFixed(s['beautyColStatus'], 150),
        if (widget.canModerate) pFixed(s['beautyColAction'], 180),
      ],
      rows: [
        for (final m in data.specialists)
          () {
            final account = s[m.linked ? 'beautyLinked' : 'beautyNotLinked'];
            return _row(
              context,
              key: Key('beauty-master-${m.id}'),
              cells: [Text(m.name), Text(account)],
              lines: [account],
              tag: stateTag(s, suspended: m.suspended, active: m.active),
              action: widget.canModerate ? _rowAction(context, BeautyModerated.specialists, m.id, m.name, m.suspended) : null,
            );
          }(),
      ],
    );
  }

  Widget _services(BuildContext context, ControlSalonDetail data) {
    final s = Strings.of(context);
    if (data.services.isEmpty) return _empty(context);
    return PTable(
      minWidth: 760,
      columns: [
        pFlex(s['beautyColService'], 4),
        pFixed(s['beautyColDuration'], 130),
        pFixed(s['beautyColPrice'], 140),
        pFixed(s['beautyColStatus'], 150),
        if (widget.canModerate) pFixed(s['beautyColAction'], 180),
      ],
      rows: [
        for (final v in data.services)
          () {
            final price = '${v.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(v.price)}';
            final minutes = '${v.minutes} ${s['beautyMinutes']}';
            return _row(
              context,
              key: Key('beauty-service-${v.id}'),
              cells: [Text(v.title), Text(minutes), Text(price)],
              lines: ['$minutes · $price'],
              tag: stateTag(s, suspended: v.suspended, active: v.active),
              action: widget.canModerate ? _rowAction(context, BeautyModerated.services, v.id, v.title, v.suspended) : null,
            );
          }(),
      ],
    );
  }
}
