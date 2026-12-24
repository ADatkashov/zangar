import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'kpi_tiles.dart';
import 'localization/admin_strings.dart';
import 'strings.dart';

/// KPI header of the clients list, in the order of ref 130: total, active, blocked, new.
/// [blocked] is null without the client directory permission, and the tile is then absent.
class ClientKpis extends StatelessWidget {
  const ClientKpis({super.key, required this.total, required this.active, required this.recent, this.blocked});
  final String total;
  final String active;
  final String recent;
  final int? blocked;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return KpiGrid(
      tiles: [
        KpiTile(
          key: const Key('kpi-clients-total'),
          label: s['cliTotal'],
          value: total,
          icon: Icons.people_outline,
          tint: z.primary,
        ),
        KpiTile(
          key: const Key('kpi-clients-active'),
          label: s['cliActive30'],
          value: active,
          icon: Icons.person_add_alt_1_outlined,
          tint: z.success.fg,
        ),
        if (blocked != null)
          KpiTile(
            key: const Key('kpi-clients-blocked'),
            label: AdminStrings.of(context)['cdBlockedKpi'],
            value: '$blocked',
            icon: Icons.block_outlined,
            tint: z.danger,
          ),
        KpiTile(
          key: const Key('kpi-clients-new'),
          label: s['cliNew7'],
          value: recent,
          icon: Icons.auto_awesome_outlined,
          tint: z.primary,
        ),
      ],
    );
  }
}
