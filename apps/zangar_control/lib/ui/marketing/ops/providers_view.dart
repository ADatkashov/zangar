import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/providers_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'integrations_section.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'provider_dry_run_screen.dart';

/// Which marketing providers are mocks, connected or missing, and a simulation per provider.
class ProvidersView extends StatelessWidget {
  const ProvidersView({super.key, required this.api, required this.center});
  final ProvidersApi api;
  final MarketingCenterApi center;

  @override
  Widget build(BuildContext context) => OpsLoad<List<Provider>>(
    prefix: 'providers',
    load: api.providers,
    builder: (context, providers, _) {
      final l = Loc.of(context);
      final canRun = AccessScope.can(context, Perm.marketingWrite);
      return ListView(key: const Key('providers-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsNote(l['ma.providersNote']),
        if (providers.isEmpty)
          OpsEmpty(key: const Key('providers-empty'), title: l['ma.noProviders'])
        else
          OpsTable(
            actionWidth: canRun ? 200 : 0,
            columns: [
              (title: l['ma.provider'], flex: 30),
              (title: l['ma.kindTitle'], flex: 20),
              (title: l['mo.status'], flex: 24),
            ],
            rows: [
              for (final p in providers)
                (
                  key: 'provider-${p.key}',
                  cells: [
                    Text(p.name, style: Theme.of(context).textTheme.titleSmall),
                    Text(codeLabel(l, 'ma.pkind', p.kind)),
                    ZStatusBadge(
                      kind: switch (p.status) { 'connected' => ZStatusKind.success, 'mock' => ZStatusKind.pending, _ => ZStatusKind.neutral },
                      label: codeLabel(l, 'ma.pstatus', p.status),
                    ),
                  ],
                  action: canRun
                      ? OutlinedButton(
                          key: Key('dry-${p.key}'),
                          style: inlineButton,
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(builder: (_) => ProviderDryRunScreen(api: api, center: center, provider: p)),
                          ),
                          child: Text(l['ma.dryRun']),
                        )
                      : null,
                  onTap: null,
                ),
            ],
          ),
        if (!canRun) OpsNote(l['ma.readOnly']),
        IntegrationsSection(api: api),
        MarketingFlagsSection(api: api),
      ]);
    },
  );
}
