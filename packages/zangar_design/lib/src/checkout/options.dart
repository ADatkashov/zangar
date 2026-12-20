import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// One row of a switch card: icon, title, subtitle and a brand switch.
class ZSwitchRow extends StatelessWidget {
  const ZSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        label: title,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(22)),
            child: Row(
              children: [
                SizedBox(
                  width: u(60),
                  child: Icon(icon, size: u(52), color: c.icon),
                ),
                SizedBox(width: u(24)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: zHomeText(
                          size: u(28),
                          weight: FontWeight.w800,
                          color: c.ink,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: u(4)),
                      Text(
                        subtitle,
                        style: zHomeText(
                          size: u(24),
                          color: c.hint,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: u(16)),
                ZBrandSwitch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand toggle: violet track when on, a soft lilac track when off, white thumb.
class ZBrandSwitch extends StatelessWidget {
  const ZBrandSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: u(83),
        height: u(50),
        padding: EdgeInsets.all(u(5)),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(u(25)),
          color: value ? c.dotActive : c.dotIdle,
        ),
        child: Container(
          width: u(40),
          height: u(40),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded card that holds rows separated by inset dividers.
class ZCheckoutCard extends StatelessWidget {
  const ZCheckoutCard({super.key, required this.children, this.soft = false});
  final List<Widget> children;

  /// Filled soft background without a border (the address comment block).
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      decoration: BoxDecoration(
        color: soft ? c.tile : c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: soft ? null : Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(30)),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(28)),
                  child: Divider(height: 1, thickness: 1, color: c.cardBorder),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
