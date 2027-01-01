import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../applications/applications_api.dart';
import '../realtime/live.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'moderation_company_record.dart';
import 'moderation_queue_states.dart';
import 'phone_queue.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// Partner applications waiting for a decision (frame 127:246063): chips, queue, record and context.
class CompanyModerationView extends StatefulWidget {
  const CompanyModerationView({super.key, required this.api, required this.tabs, required this.allList});
  final ApplicationsApi api;

  /// The paged list of every application, opened from the phone sheet.
  final WidgetBuilder allList;

  /// The queue switch, drawn first in the chip row.
  final List<Widget> tabs;

  @override
  State<CompanyModerationView> createState() => _CompanyModerationViewState();
}

class _CompanyModerationViewState extends State<CompanyModerationView> {
  static const _page = 100;
  List<ApplicationData>? _items, _every;
  Object? _error;
  String? _selected, _city, _status;

  /// The phone list (Figma 127:251990): `pending`, `approved` or `all`.
  String _view = 'pending';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // The server sorts pending applications first, so the largest page holds as many as one request can.
      final all = await widget.api.list(size: _page);
      if (!mounted) return;
      setState(() {
        _every = all;
        _items = [for (final a in all) if (a['status'] == 'SUBMITTED' || a['status'] == 'UNDER_REVIEW') a]
          ..sort((a, b) => '${a['submittedAt'] ?? ''}'.compareTo('${b['submittedAt'] ?? ''}'));
        _error = null;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  static String _field(ApplicationData a, String section, String key) => (a[section] as Map?)?[key]?.toString() ?? '';

  static String _name(ApplicationData a) {
    final trade = _field(a, 'profile', 'tradeName');
    return trade.isEmpty ? _field(a, 'company', 'officialName') : trade;
  }

  static String _cityName(String slug) => slug.isEmpty ? slug : '${slug[0].toUpperCase()}${slug.substring(1)}';

  /// `Ждут решения · N` and `Одобренные`; all statuses, the city, the status and the paged list sit in the sheet.
  Widget _phoneChips(BuildContext context, Map<String, String> cities) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final waiting = _items?.length;
    return QueueChips(
      end: [
        QueueMoreChip(
          active: _city != null || _status != null,
          onTap: () => showQueueSheet(context, (sheet, rebuild) {
            void apply(VoidCallback change) {
              setState(change);
              rebuild();
            }

            return [
              Wrap(
                spacing: 8,
                children: [
                  QueueChip(
                    key: const Key('mod-view-all'),
                    label: pq(context, 'all'),
                    selected: _view == 'all',
                    onTap: () {
                      setState(() => _view = 'all');
                      Navigator.of(sheet).pop();
                    },
                  ),
                  V31MenuChip(
                    key: const Key('mod-city'),
                    label: l['city'],
                    allLabel: l['allCities'],
                    values: cities,
                    value: _city,
                    onChanged: (v) => apply(() => _city = v),
                  ),
                  V31MenuChip(
                    key: const Key('mod-status'),
                    label: l['status'],
                    allLabel: l['allStatuses'],
                    values: {for (final v in ['SUBMITTED', 'UNDER_REVIEW']) v: s['application$v']},
                    value: _status,
                    onChanged: (v) => apply(() => _status = v),
                  ),
                ],
              ),
              ListTile(
                key: const Key('mod-application-list'),
                contentPadding: EdgeInsets.zero,
                title: Text(pq(context, 'allApplications')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  Navigator.of(sheet).pop();
                  await navigator.push<void>(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: Text(s['applicationTitle'])),
                        body: widget.allList(context),
                      ),
                    ),
                  );
                  if (mounted) await _load();
                },
              ),
            ];
          }),
        ),
      ],
      children: [
        QueueChip(
          key: const Key('mod-view-pending'),
          label: waiting == null ? pq(context, 'waiting') : l.count('waiting', waiting),
          selected: _view == 'pending',
          onTap: () => setState(() => _view = 'pending'),
        ),
        QueueChip(
          key: const Key('mod-view-approved'),
          label: pq(context, 'approved'),
          selected: _view == 'approved',
          onTap: () => setState(() => _view = 'approved'),
        ),
        if (_view == 'all')
          QueueChip(
            label: pq(context, 'all'),
            selected: true,
            onTap: () => setState(() => _view = 'pending'),
            onClear: () => setState(() => _view = 'pending'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.applications, onRefresh: _load, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final items = _items;
    final phone = phoneQueue(context);
    final source = !phone || _view == 'pending'
        ? items
        : _view == 'approved'
        ? _every?.where((a) => a['status'] == 'APPROVED').toList()
        : _every;
    final visible = [
      for (final a in source ?? const <ApplicationData>[])
        if ((_city == null || _field(a, 'profile', 'city') == _city) && (_status == null || a['status'] == _status)) a,
    ];
    Widget row(ApplicationData a, bool selected, VoidCallback onTap) {
      final form = switch (_field(a, 'company', 'legalForm')) {
        'LLP' => s['application_LLP'],
        'SOLE_TRADER' => s['application_SOLE_TRADER'],
        final other => other,
      };
      final at = DateTime.tryParse(a['submittedAt']?.toString() ?? '');
      return V31QueueItem(
        key: Key('mod-application-${a['id']}'),
        overline: [form, _cityName(_field(a, 'profile', 'city'))].where((v) => v.isNotEmpty).join(' · '),
        title: _name(a),
        subtitle: s['application${a['status']}'],
        age: at == null ? null : v31Age(context, at),
        selected: selected,
        onTap: onTap,
      );
    }

    Widget phoneRow(ApplicationData a, bool _, VoidCallback onTap) {
      final form = switch (_field(a, 'company', 'legalForm')) {
        'LLP' => s['application_LLP'],
        'SOLE_TRADER' => s['application_SOLE_TRADER'],
        final other => other,
      };
      final at = DateTime.tryParse(a['submittedAt']?.toString() ?? '');
      final status = a['status'];
      final waiting = status == 'SUBMITTED' || status == 'UNDER_REVIEW';
      return QueueRow(
        key: Key('mod-application-${a['id']}'),
        over: [form, _cityName(_field(a, 'profile', 'city'))].where((v) => v.isNotEmpty).join(' · '),
        tag: at == null || !waiting ? null : v31Age(context, at),
        tone: at != null && DateTime.now().difference(at).inDays >= 3 ? QueueTagTone.warning : QueueTagTone.neutral,
        title: _name(a),
        under: [
          s['application$status'],
          if (status == 'UNDER_REVIEW' && at != null) l.count('submitted', v31Day(context, at)),
        ].join(' · '),
        onTap: onTap,
      );
    }

    final cities = {
      for (final a in (phone ? _every : items) ?? const <ApplicationData>[])
        if (_field(a, 'profile', 'city').isNotEmpty) _field(a, 'profile', 'city'): _cityName(_field(a, 'profile', 'city')),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone) ...[
          if (widget.tabs.isNotEmpty) V31ChipRow(children: widget.tabs),
          _phoneChips(context, cities),
        ] else
        V31ChipRow(
          children: [
            ...widget.tabs,
            if (items != null) V31Pill(label: l.count('waiting', items.length), active: true, trailing: null),
            V31MenuChip(
              key: const Key('mod-city'),
              label: l['city'],
              allLabel: l['allCities'],
              values: cities,
              value: _city,
              onChanged: (v) => setState(() => _city = v),
            ),
            V31MenuChip(
              key: const Key('mod-status'),
              label: l['status'],
              allLabel: l['allStatuses'],
              values: {for (final v in ['SUBMITTED', 'UNDER_REVIEW']) v: s['application$v']},
              value: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
          ],
        ),
        Expanded(
          child: ModerationQueueBody(
            loaded: items != null,
            error: _error,
            empty: visible.isEmpty,
            capped: ((phone && _view != 'pending' ? _every : items)?.length ?? 0) >= _page ? _page : null,
            onReload: _load,
            wide: (context) {
              final selected = visible.firstWhere((a) => a['id'] == _selected, orElse: () => visible.first);
              return Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.lg, 10, ZSpace.lg, ZSpace.lg),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 340,
                      child: V31Pane(
                        padding: EdgeInsets.zero,
                        child: ListView(
                          children: [
                            for (final a in visible)
                              row(a, a == selected, () => setState(() => _selected = a['id'] as String)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: CompanyApplicationRecord(
                        key: Key('mod-record-${selected['id']}'),
                        api: widget.api,
                        id: selected['id'] as String,
                        onDecided: _load,
                        side: true,
                      ),
                    ),
                  ],
                ),
              );
            },
            rows: [
              for (final a in visible)
                Builder(
                  builder: (context) => (phone ? phoneRow : row)(a, false, () async {
                    await v31OpenRecord(
                      context,
                      _name(a),
                      CompanyApplicationRecord(api: widget.api, id: a['id'] as String, onDecided: _load),
                    );
                    await _load();
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
