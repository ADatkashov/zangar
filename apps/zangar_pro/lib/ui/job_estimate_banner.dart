import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'estimate_parts.dart';
import 'strings.dart';

/// What the customer's answer means for this estimate: amber while waiting, soft primary when approved, rose when
/// rejected. A withdrawn estimate needs no notice.
class JobEstimateBanner extends StatelessWidget {
  const JobEstimateBanner({super.key, required this.estimate});
  final Estimate estimate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final (tone, title, body) = switch (estimate.status) {
      EstimateStatus.proposed => (ZV31Tone.warning, s['estWaitingTitle'], s['estWaitingBody']),
      EstimateStatus.approved => (ZV31Tone.info, s['estApprovedTitle'], s['estApprovedBody']),
      EstimateStatus.rejected => (ZV31Tone.danger, s['estRejectedTitle'], s['estRejectedBody']),
      EstimateStatus.withdrawn => (ZV31Tone.neutral, '', ''),
    };
    if (estimate.status == EstimateStatus.withdrawn) return const SizedBox.shrink();
    return ZNotice(key: Key('estimate-banner-${estimate.id}'), tone: tone, title: title, body: body);
  }
}
