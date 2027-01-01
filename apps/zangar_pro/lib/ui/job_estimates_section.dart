import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_estimate_tile.dart';
import 'strings.dart';

/// «Price and extra work» of a job: the proposals and, on site, a new one while none is open.
class JobEstimatesSection extends StatelessWidget {
  const JobEstimatesSection({
    super.key,
    required this.estimates,
    required this.priceStage,
    required this.busy,
    required this.onWithdraw,
    required this.onOpen,
    required this.onPropose,
    this.titled = true,
  });
  final List<Estimate> estimates;
  final bool priceStage;
  final bool busy;
  final ValueChanged<Estimate> onWithdraw;
  final ValueChanged<Estimate> onOpen;
  final VoidCallback onPropose;

  /// False on the price screen, whose app bar already carries the title.
  final bool titled;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final rejected = estimates.any((e) => e.status == EstimateStatus.rejected);
    final open = estimates.any((e) => e.status == EstimateStatus.proposed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: ZSpace.md),
        if (titled) Text(s['priceTitle'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        if (estimates.isEmpty) Text(s['noEstimates'], style: t.bodyMedium?.copyWith(color: z.muted)),
        for (final e in estimates)
          JobEstimateTile(estimate: e, onWithdraw: busy ? null : () => onWithdraw(e), onOpen: () => onOpen(e)),
        if (priceStage && !open && rejected)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Text(s['rejectedHint'], style: t.bodyMedium?.copyWith(color: z.danger)),
          ),
        if (priceStage && !open)
          OutlinedButton(
            key: const Key('propose-price'),
            onPressed: busy ? null : onPropose,
            child: Text(rejected ? s['newEstimateAfterReject'] : s['proposePrice']),
          ),
      ],
    );
  }
}
