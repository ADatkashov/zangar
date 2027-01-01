import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 12 hero card: large title, switch, explanation and calendar picture.
class AvailabilityHero extends StatelessWidget {
  const AvailabilityHero({super.key, required this.on, required this.onChanged});
  final bool on;

  /// Null while saving.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 16, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF322947), Color(0xFF242133)]
              : const [ProPalette.tileMint, Color(0xFFE6E2F7)],
        ),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    on ? s['availableForOrders'] : s['unavailCardTitle'],
                    style: TextStyle(
                      fontFamily: zV31FontFamily,
                      fontWeight: FontWeight.w800,
                      color: z.ink,
                      fontSize: narrow ? 23 : 30,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 76,
                  height: 46,
                  child: Center(
                    child: Transform.scale(
                      scale: 1.4,
                      child: AvailabilitySwitch(on: on, onChanged: onChanged),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    on ? s['availabilityOnBody'] : s['unavailCardBody'],
                    style: TextStyle(fontSize: 19, height: 1.35, color: z.muted),
                  ),
                ),
                // the picture needs room: on narrow cards the text keeps the full width
                if (!narrow) ...[
                  const SizedBox(width: 8),
                  ProCalendarIllustration(available: on, size: 170),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ref 60 compact row: calendar tile, «Я доступен для заказов», switch.
class AvailabilityToggleRow extends StatelessWidget {
  const AvailabilityToggleRow({super.key, required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Row(
        children: [
          if (MediaQuery.sizeOf(context).width >= 340) ...[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: z.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.calendar_today_outlined, color: z.primary),
            ),
            const SizedBox(width: ZSpace.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  on ? s['availabilityManageOn'] : s['unavailCardTitle'],
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: z.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  on ? s['availabilityOnBody'] : s['unavailCardBody'],
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          AvailabilitySwitch(on: on, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// The one availability switch of both layouts.
class AvailabilitySwitch extends StatelessWidget {
  const AvailabilitySwitch({super.key, required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: Strings.of(context)['availableForOrders'],
    child: Switch(
      key: const Key('availability-screen-switch'),
      value: on,
      onChanged: onChanged,
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStatePropertyAll(on ? ProPalette.accent : Colors.black26),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );
}
