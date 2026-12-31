import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/providers_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Which external integrations the server has configured. Credentials are server settings: only their names are shown,
/// and nothing here can set them.
class IntegrationsSection extends StatelessWidget {
  const IntegrationsSection({super.key, required this.api});
  final ProvidersApi api;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OpsTitle(l['mk.int.title']),
        OpsNote(l['mk.int.note']),
        OpsLoad<List<Integration>>(
          prefix: 'integrations',
          compact: true,
          load: api.integrations,
          builder: (context, items, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (items.isEmpty) Text(l['mk.int.empty'], key: const Key('integrations-empty')),
              for (final i in items)
                ListTile(
                  key: Key('integration-${i.kind}-${i.key}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text('${i.key} · ${codeLabel(l, 'ma.pkind', i.kind)}'),
                  subtitle: i.missingSettings.isEmpty ? null : SelectableText('${l['mk.int.missing']}: ${i.missingSettings.join(', ')}'),
                  trailing: ZStatusBadge(
                    kind: switch (i.configuration) {
                      'configured' => ZStatusKind.success,
                      'disabled' => ZStatusKind.pending,
                      _ => ZStatusKind.neutral,
                    },
                    label: codeLabel(l, 'mk.int.state', i.configuration),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The marketing switches of the service. Switching needs `ADMINS_MANAGE` and is confirmed.
class MarketingFlagsSection extends StatefulWidget {
  const MarketingFlagsSection({super.key, required this.api});
  final ProvidersApi api;

  @override
  State<MarketingFlagsSection> createState() => _MarketingFlagsSectionState();
}

class _MarketingFlagsSectionState extends State<MarketingFlagsSection> {
  int _revision = 0;

  Future<void> _set(MarketingFlag f, bool enabled) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(
      context,
      title: l[enabled ? 'mk.flag.on' : 'mk.flag.off'],
      message: '${codeLabel(l, 'mk.flag', f.key)}. ${l['mk.flag.body']}',
      confirmLabel: l[enabled ? 'mk.flag.on' : 'mk.flag.off'],
      danger: !enabled,
    );
    if (ok == null || !mounted) return;
    await runOps(context, () => widget.api.setFlag(f.key, enabled: enabled));
    if (mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final edit = AccessScope.can(context, Perm.adminsManage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OpsTitle(l['mk.flag.title']),
        if (!edit) OpsNote(l['mk.flag.readOnly']),
        OpsLoad<List<MarketingFlag>>(
          key: ValueKey(_revision),
          prefix: 'marketing-flags',
          compact: true,
          load: widget.api.flags,
          builder: (context, flags, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in flags)
                if (edit)
                  SwitchListTile(
                    key: Key('flag-${f.key}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(codeLabel(l, 'mk.flag', f.key)),
                    value: f.enabled,
                    onChanged: (v) => _set(f, v),
                  )
                else
                  ListTile(
                    key: Key('flag-${f.key}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(codeLabel(l, 'mk.flag', f.key)),
                    trailing: ZStatusBadge(kind: f.enabled ? ZStatusKind.success : ZStatusKind.neutral, label: l[f.enabled ? 'mk.flag.isOn' : 'mk.flag.isOff']),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
