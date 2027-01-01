import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/dispute_cases_api.dart';
import '../disputes/disputes_api.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import '../ui/dispute_v31.dart';
import '../ui/localization/phone_queue_loc.dart';
import '../ui/phone_queue.dart';
import '../ui/queue_screen.dart';
import '../ui/strings.dart';
import '../ui/support_queue_screen.dart';
import '../ui/wired/derive.dart';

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
    this.cases,
  });
  final DisputesApi disputes;

  /// Overrides the dispute-case client derived from [disputes] (tests).
  final DisputeCasesApi? cases;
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
    final showSupport = segment != 0 && canSupport;
    // On a phone the queues draw their own chip row (Figma 127:245769, 127:251977), so the switch sits in their sheet.
    final inRow =
        phoneQueue(context) &&
        (showSupport ? supportSlaOf(support) != null : (cases ?? deriveDisputeCases(disputes)) != null);
    final switcher = !inRow || !canSupport
        ? null
        : Builder(
            builder: (sheet) => V31Pill(
              key: Key(showSupport ? 'seg-disputes' : 'seg-support'),
              label: pq(context, showSupport ? 'toDisputes' : 'toSupport'),
              onTap: () {
                Navigator.of(sheet).pop(); // the switch sits in the queue's sheet
                onSegment(showSupport ? 0 : 1);
              },
            ),
          );
    return Column(
      children: [
        if (!inRow) SafeArea(
          bottom: false,
          child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg, vertical: ZSpace.xs),
              children: [
                Padding(padding: const EdgeInsets.only(right: ZSpace.xs), child: chip('seg-disputes', 'tabQueue', 0)),
                if (canSupport) chip('seg-support', 'tabSupport', 1),
              ],
            ),
          ),
        ),
        Expanded(
          child: !showSupport
              ? QueueScreen(
                  key: const Key('tab-body-queue'),
                  api: disputes,
                  cases: cases,
                  switcher: switcher,
                  onGoHome: onGoHome,
                  onGoSettings: onGoSettings,
                )
              : SupportQueueScreen(
                  key: const Key('tab-body-support'),
                  api: support,
                  switcher: switcher,
                  onGoHome: onGoHome,
                  onGoSettings: onGoSettings,
                ),
        ),
      ],
    );
  }
}
