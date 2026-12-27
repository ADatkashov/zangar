import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../settings/platform_settings_api.dart';
import '../localization/platform_settings_loc.dart';
import '../section_layout.dart';
import 'settings_common.dart';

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
  Widget build(BuildContext context) {
    final p = PsStrings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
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
    return SettingsPage(
      title: p['integrations'],
      children: [
        KpiStrip(
          children: [
            for (final e in counts.entries)
              if ((e.value as num) > 0)
                zKpiTile(
                  context,
                  'int-count-${e.key}',
                  p.wire('st', e.key),
                  '${e.value}',
                  Icons.link,
                  ZangarColors.of(context).muted,
                ),
          ],
        ),
        for (final i in items)
          ZCard(
            key: Key('int-${i['key']}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.wire('int', '${i['key']}'),
                        style: t.titleMedium,
                      ),
                    ),
                    ZStatusBadge(
                      kind: integrationStatusKind('${i['status']}'),
                      label: p.wire('st', '${i['status']}'),
                    ),
                  ],
                ),
                if (i['note'] != null) Text('${i['note']}', style: muted),
                if (i['provider'] != null)
                  Text('${p['provider']}: ${i['provider']}', style: muted),
                if (i['todayCount'] != null)
                  Text('${p['today']}: ${i['todayCount']}', style: muted),
                if (i['lastActivityAt'] != null)
                  Text(
                    '${p['lastActivity']}: ${serverStamp(i['lastActivityAt'])}',
                    style: muted,
                  ),
              ],
            ),
          ),
        Text(p['intReadOnly'], style: muted),
      ],
    );
  }
}
