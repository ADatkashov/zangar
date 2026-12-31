import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/disputes_api.dart';
import '../support/support_api.dart';
import '../ui/queue_screen.dart';
import '../ui/strings.dart';
import '../ui/support_queue_screen.dart';

/// Disputes and support behind one menu entry, switched by two chips.
class DisputesSupportSection extends StatelessWidget {
  const DisputesSupportSection({
    super.key,
    required this.disputes,
    required this.support,
    required this.segment,
    required this.onSegment,
    required this.onGoHome,
    required this.onGoSettings,
  });
  final DisputesApi disputes;
  final SupportApi support;

  /// 0 = disputes, 1 = support.
  final int segment;
  final ValueChanged<int> onSegment;
  final VoidCallback onGoHome;
  final VoidCallback onGoSettings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Every support endpoint needs DISPUTES_RESOLVE; the queue itself is readable without it.
    final canSupport = AccessScope.can(context, Perm.disputesResolve);
    Widget chip(String key, String label, int value) => ChoiceChip(
      key: Key(key),
      label: Text(s[label]),
      selected: (canSupport ? segment : 0) == value,
      onSelected: (_) => onSegment(value),
    );
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
              children: [
                Padding(padding: const EdgeInsets.only(right: ZSpace.xs), child: chip('seg-disputes', 'tabQueue', 0)),
                if (canSupport) chip('seg-support', 'tabSupport', 1),
              ],
            ),
          ),
        ),
        Expanded(
          child: segment == 0 || !canSupport
              ? QueueScreen(key: const Key('tab-body-queue'), api: disputes, onGoHome: onGoHome, onGoSettings: onGoSettings)
              : SupportQueueScreen(
                  key: const Key('tab-body-support'),
                  api: support,
                  onGoHome: onGoHome,
                  onGoSettings: onGoSettings,
                ),
        ),
      ],
    );
  }
}
