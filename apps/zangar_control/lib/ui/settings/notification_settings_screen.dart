import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../settings/platform_settings_api.dart';
import '../localization/platform_settings_loc.dart';
import '../review_pager.dart';
import '../localization/settings_v31_loc.dart';
import 'settings_common.dart';
import 'v31_parts.dart';

/// Notification channels and the push template catalog (slot 112). The server offers no write, so there are no toggles.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  /// A section heading kept apart from the facts above it.
  Widget _headingBelow(String text, TextStyle style) =>
      Padding(padding: const EdgeInsets.only(top: ZSpace.md), child: Text(text, style: style));

  static const _limit = 20;
  final _search = TextEditingController();
  Map<String, dynamic>? _data;
  Object? _error;
  String? _app, _category;
  int _offset = 0, _generation = 0;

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
    final generation = ++_generation;
    setState(() => _error = null);
    try {
      final data = await widget.api.notifications(
        app: _app,
        category: _category,
        q: _search.text,
        offset: _offset,
        limit: _limit,
      );
      if (mounted && generation == _generation) setState(() => _data = data);
    } on Object catch (e) {
      if (mounted && generation == _generation) {
        setState(() {
          _data = null;
          _error = e;
        });
      }
    }
  }

  void _page(int step) {
    _offset += step;
    _load();
  }

  void _filter(VoidCallback change) {
    change();
    _offset = 0;
    _load();
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final p = PsStrings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final heading = ZV31Text.subtitle.copyWith(color: z.ink);
    final data = _data;
    Widget chips(
      String group,
      String all,
      String? selected,
      List<String> values,
      ValueChanged<String?> pick,
    ) => Wrap(
      spacing: ZSpace.xs,
      runSpacing: ZSpace.xs,
      children: [
        for (final v in <String?>[null, ...values])
          V31TabChip(
            key: Key('nt-$group-${v ?? 'all'}'),
            label: v == null ? p[all] : p.wire(group, v),
            selected: selected == v,
            onTap: () => pick(v),
          ),
      ],
    );
    final filters = [
      chips('app', 'allApps', _app, const [
        'client',
        'business',
        'pro',
        'control',
      ], (v) => _filter(() => _app = v)),
      chips('cat', 'allCategories', _category, const [
        'orders',
        'reminders',
        'support',
      ], (v) => _filter(() => _category = v)),
      TextField(
        key: const Key('nt-search'),
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _filter(() {}),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: p['search'],
        ),
      ),
    ];
    if (data == null) {
      return SettingsPage(
        title: p['notificationsTitle'],
        children: [
          for (final f in filters) SettingsInset(child: f),
          SettingsPending(error: _error, onRetry: _load),
        ],
      );
    }
    final channels = (data['channels'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final delivery = (data['delivery'] as Map? ?? const {})
        .cast<String, dynamic>();
    final rows = (data['templates'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final total = (data['templateTotal'] as num?)?.toInt() ?? rows.length;
    List<String> details(Map<String, dynamic> r) => [
      for (final c in r['channels'] as List? ?? const []) p.wire('ch', '$c'),
      (r['locales'] as List? ?? const []).join(' / ').toUpperCase(),
      if (r['highPriority'] == true) p['highPriority'],
      if (r['silent'] == true) p['silent'],
    ];
    Widget template(Map<String, dynamic> r) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${r['event']}', style: ZV31Text.body.copyWith(color: z.ink)),
        Text('${r['code']} · ${details(r).join(' · ')}', style: muted),
      ],
    );
    final phone = settingsPhone(context);
    return SettingsPage(
      title: p['notificationsTitle'],
      children: [
        if (phone)
          Column(
            key: const Key('nt-channels'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ZSpace.xs,
            children: [
              for (final c in channels)
                SettingsRow(
                  key: Key('nt-channel-${c['key']}'),
                  title: p.wire('ch', '${c['key']}'),
                  lines: [if (c['note'] != null) '${c['note']}'],
                  value: p.wire('st', '${c['status']}'),
                ),
            ],
          )
        else
        V31Pane(
          key: const Key('nt-channels'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              V31Heading(p['channels']),
              for (final c in channels)
                V31ListRow(
                  key: Key('nt-channel-${c['key']}'),
                  title: p.wire('ch', '${c['key']}'),
                  subtitle: c['note'] == null ? null : '${c['note']}',
                  trailing: ZV31StatusTag(
                    p.wire('st', '${c['status']}'),
                    tone: v31IntegrationTone('${c['status']}'),
                  ),
                ),
            ],
          ),
        ),
        SettingsInset(child: Text(p['delivery'], style: heading)),
        if (phone)
          Column(
            children: [
              for (final k in const ['devices', 'queued', 'accepted', 'dead', 'suppressed'])
                Padding(
                  key: Key('nt-delivery-$k'),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: V31Line(p[k], '${delivery[k] ?? '—'}'),
                ),
            ],
          )
        else
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final k in const ['devices', 'queued', 'accepted', 'dead', 'suppressed'])
              SizedBox(
                width: 160,
                child: V31Pane(
                  key: Key('nt-delivery-$k'),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p[k], style: muted),
                      Text('${delivery[k] ?? '—'}', style: ZV31Text.title.copyWith(color: z.ink)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        SettingsInset(child: Text('${p['lastAccepted']}: ${serverStamp(delivery['lastAcceptedAt'])}', style: muted)),
        SettingsInset(child: _headingBelow('${p['templates']} · $total', heading)),
        for (final f in filters) SettingsInset(child: f),
        if (rows.isEmpty)
          SettingsInset(child: Text(p['empty'], key: const Key('nt-empty'), style: muted)),
        if (rows.isNotEmpty && phone)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in rows)
                Container(
                  key: Key('nt-template-${r['code']}'),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: z.divider))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      template(r),
                      Text('${p.wire('app', '${r['app']}')} · ${p.wire('cat', '${r['category']}')}', style: muted),
                    ],
                  ),
                ),
            ],
          ),
        if (rows.isNotEmpty && !phone)
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 600
                ? V31Table(
                    columns: [(own['colTemplate'], 60), (own['colApp'], 20), (own['colCategory'], 20)],
                    rows: [
                      for (final r in rows)
                        (
                          key: Key('nt-template-${r['code']}'),
                          selected: false,
                          onTap: null,
                          cells: [
                            template(r),
                            Text(p.wire('app', '${r['app']}')),
                            Text(p.wire('cat', '${r['category']}')),
                          ],
                        ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: ZSpace.sm,
                    children: [
                      for (final r in rows)
                        V31Pane(
                          key: Key('nt-template-${r['code']}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              template(r),
                              Text(
                                '${p.wire('app', '${r['app']}')} · ${p.wire('cat', '${r['category']}')}',
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        if (total > _limit)
          ReviewPager(
            from: _offset + 1,
            to: _offset + rows.length,
            canPrev: _offset > 0,
            canNext: _offset + rows.length < total,
            onPrev: () => _page(-_limit),
            onNext: () => _page(_limit),
          ),
        SettingsInset(child: Text(p['readOnly'], style: muted)),
      ],
    );
  }
}
