import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Wire values accepted by `POST /partner/booking-requests/{id}/reschedule` (`reason`).
const rescheduleReasons = ['client_request', 'master_busy', 'materials_needed', 'other'];

/// Reason picker of the reschedule screen (BZ-V3-052): four radio rows, exactly one selected.
class RescheduleReasonList extends StatelessWidget {
  const RescheduleReasonList({super.key, required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final code in rescheduleReasons)
          Semantics(
            selected: code == selected,
            inMutuallyExclusiveGroup: true,
            child: MergeSemantics(
              child: InkWell(
                key: Key('reschedule-reason-$code'),
                onTap: () => onChanged(code),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Row(children: [
                    Icon(code == selected ? Icons.radio_button_checked : Icons.radio_button_off, color: code == selected ? z.primary : z.inkMuted),
                    const SizedBox(width: 16),
                    Expanded(child: Text(s['rescheduleReason_$code'], style: ZV31Text.body.copyWith(color: z.ink))),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
