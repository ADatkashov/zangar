import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/platform_settings_loc.dart';
import 'settings_common.dart';

/// Result of the read-only integrity check; counts come from the server.
class IntegrityCard extends StatelessWidget {
  const IntegrityCard({super.key, required this.result, required this.onRun});
  final Map<String, dynamic>? result;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context) {
    final p = PsStrings.of(context);
    final t = Theme.of(context).textTheme;
    final r = result;
    return ZCard(
      key: const Key('mt-integrity'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(p['integrity'], style: t.titleMedium)),
              IntrinsicWidth(
                child: OutlinedButton(
                  key: const Key('mt-integrity-run'),
                  onPressed: onRun,
                  child: Text(p['integrityRun']),
                ),
              ),
            ],
          ),
          if (r != null) ...[
            Text(
              '${p[r['status'] == 'ok' ? 'integrityOk' : 'integrityWarn']} · ${serverStamp(r['checkedAt'])}',
            ),
            for (final c
                in (r['checks'] as List? ?? const [])
                    .cast<Map<String, dynamic>>())
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  c['status'] == 'ok'
                      ? Icons.check_circle_outline
                      : Icons.warning_amber,
                ),
                title: Text(p.wire('check', '${c['key']}')),
                trailing: Text('${c['count']}'),
              ),
          ],
        ],
      ),
    );
  }
}

/// Latest maintenance changes. The actor is an opaque subject and is not shown.
class JournalCard extends StatelessWidget {
  const JournalCard({super.key, required this.entries});
  final List<Map<String, dynamic>> entries;

  @override
  Widget build(BuildContext context) {
    final p = PsStrings.of(context);
    final t = Theme.of(context).textTheme;
    return ZCard(
      key: const Key('mt-journal'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p['journal'], style: t.titleMedium),
          if (entries.isEmpty) Text(p['journalEmpty']),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.xs),
              child: Text(
                '${serverStamp(e['at'])} · ${p.wire('act', '${e['action']}')}',
              ),
            ),
        ],
      ),
    );
  }
}
