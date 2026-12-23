import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 29: the action row under the route map - open navigation (real address or
/// coordinates through the existing directions channel) and the platform-mediated
/// call (the consumer number is never shown). The mock's chat button stays absent:
/// there is no consumer-Pro messaging in the Pro MVP.
class JobRouteActions extends StatelessWidget {
  const JobRouteActions({super.key, required this.job, required this.busy, required this.onDirections, required this.onCall});
  final Job job;
  final bool busy;
  final Future<void> Function() onDirections;
  final Future<void> Function() onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canNavigate = job.street.trim().isNotEmpty || (job.latitude != null && job.longitude != null);
    final label = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w700);
    final nav = FilledButton.icon(
      key: const Key('job-directions'),
      onPressed: canNavigate ? onDirections : null,
      icon: const Icon(Icons.near_me_outlined, size: 22),
      label: Text(s['openNavigation'], maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: const Color(0xFF028156),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: label,
      ),
    );
    final call = FilledButton.icon(
      key: const Key('route-call'),
      onPressed: busy ? null : onCall,
      icon: const Icon(Icons.call_outlined, size: 22),
      label: Text(s['callAction'], maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: ProPalette.tile(dark),
        foregroundColor: z.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: label,
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        // Narrow widths or enlarged text stack the two actions instead of clipping labels.
        final stacked = bounds.maxWidth < 360 || MediaQuery.textScalerOf(context).scale(16) > 20;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [nav, const SizedBox(height: ZSpace.sm), call],
          );
        }
        return Row(
          children: [
            Expanded(flex: 6, child: nav),
            const SizedBox(width: ZSpace.sm),
            Expanded(flex: 4, child: call),
          ],
        );
      },
    );
  }
}
