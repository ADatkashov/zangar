import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../settings/platform_settings_api.dart';
import '../localization/platform_settings_loc.dart';
import '../review_pager.dart';
import '../section_layout.dart';
import 'settings_common.dart';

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
  Widget build(BuildContext context) {
    final p = PsStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final muted = t.bodySmall?.copyWith(color: z.muted);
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
          ChoiceChip(
            key: Key('nt-$group-${v ?? 'all'}'),
            label: Text(v == null ? p[all] : p.wire(group, v)),
            selected: selected == v,
            onSelected: (_) => pick(v),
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
          ...filters,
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
    return SettingsPage(
      title: p['notificationsTitle'],
      children: [
        ZCard(
          key: const Key('nt-channels'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p['channels'], style: t.titleMedium),
              for (final c in channels)
                ListTile(
                  key: Key('nt-channel-${c['key']}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.wire('ch', '${c['key']}')),
                  subtitle: c['note'] == null
                      ? null
                      : Text('${c['note']}', style: muted),
                  trailing: ZStatusBadge(
                    kind: integrationStatusKind('${c['status']}'),
                    label: p.wire('st', '${c['status']}'),
                  ),
                ),
            ],
          ),
        ),
        Text(p['delivery'], style: t.titleMedium),
        KpiStrip(
          children: [
            for (final k in const [
              'devices',
              'queued',
              'accepted',
              'dead',
              'suppressed',
            ])
              zKpiTile(
                context,
                'nt-delivery-$k',
                p[k],
                '${delivery[k] ?? '—'}',
                Icons.send_outlined,
                z.muted,
              ),
          ],
        ),
        Text(
          '${p['lastAccepted']}: ${serverStamp(delivery['lastAcceptedAt'])}',
          style: muted,
        ),
        Text('${p['templates']} · $total', style: t.titleMedium),
        ...filters,
        if (rows.isEmpty)
          Text(p['empty'], key: const Key('nt-empty'), style: muted),
        for (final r in rows)
          ZCard(
            key: Key('nt-template-${r['code']}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r['event']}', style: t.titleSmall),
                Text('${r['code']}', style: muted),
                Text(
                  [
                    p.wire('app', '${r['app']}'),
                    p.wire('cat', '${r['category']}'),
                    for (final c in r['channels'] as List? ?? const [])
                      p.wire('ch', '$c'),
                    (r['locales'] as List? ?? const [])
                        .join(' / ')
                        .toUpperCase(),
                    if (r['highPriority'] == true) p['highPriority'],
                    if (r['silent'] == true) p['silent'],
                  ].join(' · '),
                  style: muted,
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
        Text(p['readOnly'], style: muted),
      ],
    );
  }
}
