import 'package:material_ui/material_ui.dart';

import 'localization/admin_strings.dart';
import 'people_v31.dart';
import 'strings.dart';

/// KPI header of the clients list: total, active, blocked, new.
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
    return PKpiRow(
      tiles: [
        PKpi(key: const Key('kpi-clients-total'), label: s['cliTotal'], value: total),
        PKpi(key: const Key('kpi-clients-active'), label: s['cliActive30'], value: active),
        PKpi(key: const Key('kpi-clients-new'), label: s['cliNew7'], value: recent),
        if (blocked != null)
          PKpi(key: const Key('kpi-clients-blocked'), label: AdminStrings.of(context)['cdBlockedKpi'], value: '$blocked'),
      ],
    );
  }
}
