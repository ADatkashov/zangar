import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

/// Wire values accepted by `POST /partner/booking-requests/{id}/reschedule` (`reason`).
const rescheduleReasons = ['client_request', 'master_busy', 'materials_needed', 'other'];

/// Reason picker of the reschedule screen (ref 26 «Причина переноса»): four radio cards, exactly one selected.
class RescheduleReasonList extends StatelessWidget {
  const RescheduleReasonList({super.key, required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final code in rescheduleReasons)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.xs),
            child: Semantics(
              selected: code == selected,
              inMutuallyExclusiveGroup: true,
              label: s['rescheduleReason_$code'],
              child: Material(
                color: code == selected ? (dark ? BizColors.brandSurfaceDark : BizColors.brandSelected) : colors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: code == selected ? BizColors.brand : colors.outline.withValues(alpha: 0.6),
                    width: code == selected ? 1.6 : 1,
                  ),
                ),
                child: InkWell(
                  key: Key('reschedule-reason-$code'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onChanged(code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 9),
                    child: Row(
                      children: [
                        Expanded(child: Text(s['rescheduleReason_$code'], style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
                        const SizedBox(width: ZSpace.sm),
                        _Radio(selected: code == selected),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? BizColors.brand : BizColors.radioIdle, width: 2),
      ),
      child: selected
          ? Center(child: Container(width: 13, height: 13, decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.brand)))
          : null,
    );
  }
}
