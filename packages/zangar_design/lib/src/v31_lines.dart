import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_layout.dart';
import 'v31_theme.dart';

/// `V3/SectionHeader`: a 48 px row with the section title and an optional text action.
class ZV31SectionHeader extends StatelessWidget {
  const ZV31SectionHeader({super.key, required this.title, this.action, this.actionKey, this.onAction});

  final String title;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  static const _button = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: _button.height),
      child: action == null
          ? Align(alignment: AlignmentDirectional.centerStart, child: _heading(z))
          : ZV31EndOrBelow(
              centerEnd: true,
              start: _heading(z),
              end: TextButton(
                key: actionKey,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: _button),
                onPressed: onAction,
                child: Text(action!, style: ZV31Text.label.copyWith(color: z.primary)),
              ),
            ),
    );
  }

  Widget _heading(ZV31 z) => Semantics(
    header: true,
    child: Text(title, style: ZV31Text.section.copyWith(color: z.ink)),
  );
}

/// `V3/SummaryLine`: a price or detail line. [total] is the bold sum at the end of a breakdown; with [onTap] the
/// value is a link. The value moves under the label when both do not fit.
class ZV31SummaryLine extends StatelessWidget {
  const ZV31SummaryLine({super.key, required this.label, required this.value, this.total = false, this.onTap});

  final String label;
  final String value;
  final bool total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final link = onTap != null;
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: link ? WrapCrossAlignment.center : WrapCrossAlignment.start,
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(
              label,
              style: total ? ZV31Text.subtitle.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted),
            ),
            Text(
              value,
              style: total
                  ? ZV31Text.title.copyWith(color: z.ink)
                  : ZV31Text.bodyStrong.copyWith(color: link ? z.primary : z.ink),
            ),
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: link
          ? InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(heightFactor: 1, child: line),
              ),
            )
          : line,
    );
  }
}
