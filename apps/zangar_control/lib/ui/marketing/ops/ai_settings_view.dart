import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/ai_settings_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ai_settings_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The AI limits and this month's usage. Changing them is the owner's step (`ADMINS_MANAGE`).
class AiSettingsView extends StatelessWidget {
  const AiSettingsView({super.key, required this.api});
  final AiSettingsApi api;

  @override
  Widget build(BuildContext context) => OpsLoad<({AiSettings settings, AiUsage usage})>(
    prefix: 'ai-settings',
    load: api.read,
    builder: (context, d, reload) {
      final l = Loc.of(context);
      final s = d.settings;
      final u = d.usage;
      final edit = AccessScope.can(context, Perm.adminsManage);
      Widget line(String key, String value) =>
          ListTile(key: Key('ai-$key'), contentPadding: EdgeInsets.zero, title: Text(l['mk.ai.$key']), trailing: Text(value));
      return ListView(
        key: const Key('ai-settings-scroll'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          OpsNote(l['mk.ai.note']),
          OpsTitle(l['mk.ai.limits']),
          line('autonomy', '${s.autonomyLevel}'),
          line('stop', l[s.emergencyStop ? 'mk.yes' : 'mk.no']),
          line('external', l[s.externalOpsEnabled ? 'mk.yes' : 'mk.no']),
          line('autopilot', l[s.autopilotEnabled ? 'mk.yes' : 'mk.no']),
          line('monthly', '${usd(s.monthlyLimitMicroUsd)} USD'),
          line('daily', tenge(s.maxDailySpendTenge)),
          line('total', tenge(s.maxTotalSpendTenge)),
          OpsTitle(l['mk.ai.usage']),
          line('spent', '${usd(u.monthMicroUsd)} USD'),
          line('requests', '${u.requests}'),
          line('mock', '${u.mockRequests}'),
          if (s.updatedAt != null) OpsNote('${l['mo.updated']}: ${dateTime(s.updatedAt!)}${s.updatedBy == null ? '' : ' · ${s.updatedBy}'}'),
          if (edit)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: const Key('ai-edit'),
                style: inlineButton,
                onPressed: () async {
                  if (await pushFormPage(context, AiSettingsForm(api: api, settings: s)) == true) reload();
                },
                child: Text(l['mct.edit']),
              ),
            )
          else
            OpsNote(l['mk.ai.readOnly']),
        ],
      );
    },
  );
}
