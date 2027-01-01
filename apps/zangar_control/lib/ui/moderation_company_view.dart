import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../applications/applications_api.dart';
import '../realtime/live.dart';
import 'localization/moderation_v31_loc.dart';
import 'moderation_company_record.dart';
import 'moderation_queue_states.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// Partner applications waiting for a decision (frame 127:246063): chips, queue, record and context.
class CompanyModerationView extends StatefulWidget {
  const CompanyModerationView({super.key, required this.api, required this.tabs});
  final ApplicationsApi api;

  /// The queue switch, drawn first in the chip row.
  final List<Widget> tabs;

  @override
  State<CompanyModerationView> createState() => _CompanyModerationViewState();
}

class _CompanyModerationViewState extends State<CompanyModerationView> {
  static const _page = 100;
  List<ApplicationData>? _items;
  Object? _error;
  String? _selected, _city, _status;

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

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.applications, onRefresh: _load, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final items = _items;
    final visible = [
      for (final a in items ?? const <ApplicationData>[])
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

    final cities = {
      for (final a in items ?? const <ApplicationData>[])
        if (_field(a, 'profile', 'city').isNotEmpty) _field(a, 'profile', 'city'): _cityName(_field(a, 'profile', 'city')),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            capped: (items?.length ?? 0) >= _page ? _page : null,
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
                  builder: (context) => row(a, false, () async {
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
