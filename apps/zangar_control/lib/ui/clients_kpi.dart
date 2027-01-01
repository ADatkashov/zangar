import 'package:material_ui/material_ui.dart';

import 'people_v31.dart';
import 'strings.dart';

/// KPI header of the clients list, as frame 127:246337 draws it: total, active, new.
class ClientKpis extends StatelessWidget {
  const ClientKpis({super.key, required this.total, required this.active, required this.recent});
  final String total;
  final String active;
  final String recent;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PKpiRow(
      tiles: [
        PKpi(key: const Key('kpi-clients-total'), label: s['cliTotal'], value: total),
        PKpi(key: const Key('kpi-clients-active'), label: s['cliActive30'], value: active),
        PKpi(key: const Key('kpi-clients-new'), label: s['cliNew7'], value: recent),
      ],
    );
  }
}
