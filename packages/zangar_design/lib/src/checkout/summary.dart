import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// One line of the confirmation summary: icon, small caption, value and an optional "change" action.
class ZSummaryRow extends StatelessWidget {
  const ZSummaryRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onChange,
    this.changeLabel = '',
    this.valueColor,
    this.extra,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onChange;
  final String changeLabel;
  final Color? valueColor;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: u(56),
            child: Icon(icon, size: u(46), color: c.icon),
          ),
          SizedBox(width: u(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: zHomeText(size: u(23), color: c.hint, height: 1.2),
                ),
                SizedBox(height: u(4)),
                Text(
                  value,
                  style: zHomeText(
                    size: u(28),
                    weight: FontWeight.w700,
                    color: valueColor ?? c.ink,
                    height: 1.3,
                  ),
                ),
                if (extra != null) ...[SizedBox(height: u(12)), extra!],
              ],
            ),
          ),
          if (onChange != null)
            Semantics(
              button: true,
              label: '$changeLabel: $label',
              child: InkWell(
                onTap: onChange,
                borderRadius: BorderRadius.circular(u(16)),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: u(10),
                    vertical: u(8),
                  ),
                  child: Text(
                    changeLabel,
                    style: zHomeText(
                      size: u(25),
                      weight: FontWeight.w700,
                      color: c.accent,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
