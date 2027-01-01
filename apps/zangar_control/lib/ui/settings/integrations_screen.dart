import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../settings/platform_settings_api.dart';
import '../localization/platform_settings_loc.dart';
import '../localization/settings_v31_loc.dart';
import 'settings_common.dart';
import 'v31_parts.dart';

/// Integrations (slot 115): the server's factual statuses. There is no configuration endpoint, so no actions are drawn.
class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  State<IntegrationsScreen> createState() => _IntegrationsScreenState();
}

class _IntegrationsScreenState extends State<IntegrationsScreen> {
  Map<String, dynamic>? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await widget.api.integrations();
      if (mounted) setState(() => _data = data);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final p = PsStrings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final data = _data;
    if (data == null) {
      return SettingsPage(
        title: p['integrations'],
        children: [SettingsPending(error: _error, onRetry: _load)],
      );
    }
    final counts = (data['counts'] as Map? ?? const {}).cast<String, dynamic>();
    final items = (data['items'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    String name(Map<String, dynamic> i) => p.wire('int', '${i['key']}');
    String purpose(Map<String, dynamic> i) {
      final key = 'purpose.${i['key']}';
      return own[key] == key ? '—' : own[key];
    }

    List<String> facts(Map<String, dynamic> i) => [
      if (i['note'] != null) '${i['note']}',
      if (i['provider'] != null) '${p['provider']}: ${i['provider']}',
      if (i['todayCount'] != null) '${p['today']}: ${i['todayCount']}',
      if (i['lastActivityAt'] != null) '${p['lastActivity']}: ${serverStamp(i['lastActivityAt'])}',
    ];
    Widget tag(Map<String, dynamic> i) => Align(
      alignment: Alignment.centerLeft,
      child: ZV31StatusTag(p.wire('st', '${i['status']}'), tone: v31IntegrationTone('${i['status']}')),
    );
    if (settingsPhone(context)) {
      return SettingsPage(
        title: p['integrations'],
        children: [
          SettingsCaption(own['intCaption']),
          for (final i in items)
            SettingsRow(
              key: Key('int-${i['key']}'),
              title: name(i),
              // The frame shows the provider alone; the other server facts follow it so none is lost.
              lines: [
                if (i['provider'] != null) '${i['provider']}',
                if (purpose(i) != '—') purpose(i),
                if (i['note'] != null) '${i['note']}',
                if (i['todayCount'] != null) '${p['today']}: ${i['todayCount']}',
                if (i['lastActivityAt'] != null) '${p['lastActivity']}: ${serverStamp(i['lastActivityAt'])}',
              ],
              value: p.wire('st', '${i['status']}'),
            ),
          SettingsCaption(p['intReadOnly']),
        ],
      );
    }
    return SettingsPage(
      title: p['integrations'],
      children: [
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            for (final e in counts.entries)
              if ((e.value as num) > 0)
                ZV31StatusTag(
                  '${p.wire('st', e.key)}: ${e.value}',
                  key: Key('int-count-${e.key}'),
                  tone: v31IntegrationTone(e.key),
                  showIcon: false,
                ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 600
              ? V31Table(
                  columns: [(own['colIntegration'], 40), (own['colPurpose'], 38), (own['colStatus'], 22)],
                  rows: [
                    for (final i in items)
                      (
                        key: Key('int-${i['key']}'),
                        selected: false,
                        onTap: null,
                        cells: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [Text(name(i)), for (final f in facts(i)) Text(f, style: muted)],
                          ),
                          Text(purpose(i)),
                          tag(i),
                        ],
                      ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: ZSpace.sm,
                  children: [
                    for (final i in items)
                      V31Pane(
                        key: Key('int-${i['key']}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(name(i), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                            tag(i),
                            Text(purpose(i), style: ZV31Text.body.copyWith(color: z.ink)),
                            for (final f in facts(i)) Text(f, style: muted),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        Text(p['intReadOnly'], style: muted),
      ],
    );
  }
}
