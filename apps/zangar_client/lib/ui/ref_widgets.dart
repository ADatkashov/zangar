import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Building blocks of the approved Client mock-ups (design/home-services/client): lavender page wash, white bordered cards,
/// grouped list rows. Colours come from [ZHomeColors] (light follows the references, dark keeps the structure).
TextStyle refText(BuildContext context, {double size = 14, FontWeight weight = FontWeight.w600, Color? color, double? height}) =>
    zHomeText(size: size, weight: weight, color: color ?? ZHomeColors.of(context).ink, height: height);

/// Page background of the profile-style screens: a soft lavender glow from the top right on the page colour.
class RefBackdrop extends StatelessWidget {
  const RefBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.page,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [const Color(0xFF1A1636), c.page] : [const Color(0xFFEDE6FF), const Color(0xFFF6F2FF), c.page],
          stops: dark ? const [0, 0.35] : const [0, 0.28, 0.62],
        ),
      ),
      child: child,
    );
  }
}

/// White card with the 1 px lavender border of the mock-ups.
class RefCard extends StatelessWidget {
  const RefCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 18, this.onTap, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: BorderSide(color: c.cardBorder));
    return Material(
      color: color ?? c.card,
      shape: shape,
      shadowColor: const Color(0x1A2D1DCC),
      elevation: 0,
      child: InkWell(customBorder: shape, onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// One row of a grouped list card: indigo icon, label, optional value, chevron.
class RefRow extends StatelessWidget {
  const RefRow({super.key, required this.icon, required this.label, required this.onTap, this.value, this.danger = false, this.chevron = true});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool danger;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final tone = danger ? const Color(0xFFE5202E) : c.accent;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(children: [
            Icon(icon, size: 20, color: tone),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: refText(context, size: 13, weight: FontWeight.w600, color: danger ? tone : null))),
            if (value != null) ...[
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(value!, maxLines: 1, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: refText(context, size: 12, weight: FontWeight.w500, color: c.hint))),
              const SizedBox(width: 6),
            ],
            if (chevron) Icon(Icons.chevron_right_rounded, size: 20, color: c.ink),
          ]),
        ),
      ),
    );
  }
}

/// Card holding [rows] separated by hairlines inset to the label.
class RefGroup extends StatelessWidget {
  const RefGroup({super.key, required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return RefCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 44, endIndent: 12, color: c.cardBorder),
          rows[i],
        ],
      ]),
    );
  }
}

/// Primary action of the mock-ups: full-width stadium with the indigo gradient. Wraps a real [FilledButton] (same semantics,
/// disabled state, key on the button) so tests and accessibility behave as before.
class RefGradientButton extends StatelessWidget {
  const RefGradientButton({super.key, this.buttonKey, required this.label, required this.onPressed, this.icon, this.height = 52});
  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled ? const LinearGradient(colors: [Color(0xFF4100DF), Color(0xFF692BFF)]) : null,
        color: enabled ? null : ZHomeColors.of(context).dotIdle,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        style: FilledButton.styleFrom(backgroundColor: Colors.transparent, disabledBackgroundColor: Colors.transparent, shadowColor: Colors.transparent, minimumSize: Size.fromHeight(height), shape: const StadiumBorder()),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center, style: refText(context, size: 15, weight: FontWeight.w700, color: Colors.white))),
        ]),
      ),
    );
  }
}

/// Secondary action: lavender stadium with indigo/ink label.
class RefSoftButton extends StatelessWidget {
  const RefSoftButton({super.key, this.buttonKey, this.ink = false, required this.label, required this.onPressed, this.icon, this.height = 50});
  final bool ink;
  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final fg = ink ? c.ink : c.accent;
    return FilledButton(
      key: buttonKey,
      onPressed: onPressed,
      style: FilledButton.styleFrom(backgroundColor: c.accentSoft, foregroundColor: fg, minimumSize: Size.fromHeight(height), shape: const StadiumBorder()),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
        Flexible(child: Text(label, textAlign: TextAlign.center, style: refText(context, size: 15, weight: FontWeight.w700, color: fg))),
      ]),
    );
  }
}

/// Kazakhstan flag chip used in the phone field (sky blue field, sun disc).
class KzFlag extends StatelessWidget {
  const KzFlag({super.key, this.width = 28, this.height = 20});
  final double width, height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: CustomPaint(size: Size(width, height), painter: const _KzPainter()),
      );
}

class _KzPainter extends CustomPainter {
  const _KzPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF00AFCA));
    final c = Offset(size.width * 0.5, size.height * 0.5);
    final sun = Paint()..color = const Color(0xFFFEC50C);
    canvas.drawCircle(c, size.height * 0.2, sun);
    for (var i = 0; i < 16; i++) {
      final a = i * 3.14159265 / 8;
      final p1 = c + Offset.fromDirection(a, size.height * 0.26);
      final p2 = c + Offset.fromDirection(a, size.height * 0.36);
      canvas.drawLine(p1, p2, sun..strokeWidth = 1);
    }
  }

  @override
  bool shouldRepaint(covariant _KzPainter oldDelegate) => false;
}
