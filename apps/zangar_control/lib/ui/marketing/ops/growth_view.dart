import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/growth_api.dart';
import '../../localization/loc.dart';
import 'growth_sections.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

const _parts = ['funnels', 'summary', 'retention', 'revenue', 'supply'];

/// Growth analytics: the server's aggregates, one report at a time. Withheld and unavailable figures stay visibly so.
class GrowthView extends StatefulWidget {
  const GrowthView({super.key, required this.api});
  final GrowthApi api;

  @override
  State<GrowthView> createState() => _GrowthViewState();
}

class _GrowthViewState extends State<GrowthView> {
  String _part = 'funnels';
  int _days = 30;
  int _months = 6;
  String _city = '';

  /// City codes the server has supply or demand for; empty (no city filter) when that read fails.
  List<String> _cities = const [];

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  Future<void> _loadCities() async {
    try {
      final d = await widget.api.supplyDemand(365);
      if (mounted) setState(() => _cities = [for (final c in d.cities) if (c.city != 'unknown') c.city]);
    } catch (_) {
      // The report itself shows the failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final retention = _part == 'retention';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Height-bounded: at large text the filters scroll instead of pushing the report off the screen.
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.3),
        child: SingleChildScrollView(
          key: const Key('growth-filters'),
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
          child: Wrap(spacing: ZSpace.md, runSpacing: ZSpace.xs, children: [
            OpsChips(prefix: 'growth-part', values: {for (final p in _parts) p: l['mg.part.$p']}, selected: _part, onSelected: (v) => setState(() => _part = v)),
            if (retention)
              OpsChips(
                prefix: 'growth-months',
                values: {for (final m in const [3, 6, 12]) '$m': '$m ${l['mg.monthsShort']}'},
                selected: '$_months',
                onSelected: (v) => setState(() => _months = int.parse(v)),
              )
            else
              OpsChips(
                prefix: 'growth-days',
                values: {for (final d in const [7, 30, 90, 365]) '$d': '$d ${l['mg.daysShort']}'},
                selected: '$_days',
                onSelected: (v) => setState(() => _days = int.parse(v)),
              ),
            if (_cities.isNotEmpty)
              OpsChips(prefix: 'growth-city', values: {'': l['mg.allCities'], for (final c in _cities) c: c}, selected: _city, onSelected: (v) => setState(() => _city = v)),
            if (_city.isNotEmpty && (_part == 'funnels' || _part == 'summary')) OpsNote(l['mg.cityNoAppEvents']),
          ]),
        ),
      ),
      Expanded(child: _report()),
    ]);
  }

  Widget _load<T>(Future<T> Function() load, List<Widget> Function(BuildContext, T) body) => OpsLoad<T>(
    key: ValueKey('$_part|$_days|$_months|$_city'),
    prefix: 'growth',
    load: load,
    builder: (context, d, _) => ListView(key: const Key('growth-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: body(context, d)),
  );

  Widget _report() => switch (_part) {
    'funnels' => _load<Funnels>(() => widget.api.funnels(_days, _city), funnelBlocks),
    'summary' => _load<GrowthSummary>(() => widget.api.summary(_days, _city), summaryBlocks),
    'retention' => _load<Retention>(() => widget.api.retention(_months, _city), retentionBlocks),
    'revenue' => _load<Revenue>(() => widget.api.revenue(_days, _city), revenueBlocks),
    _ => _load<SupplyDemand>(() => widget.api.supplyDemand(_days, _city), supplyBlocks),
  };
}
