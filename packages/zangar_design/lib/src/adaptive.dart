import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'tokens.g.dart';

/// Window width classes. Thresholds are the `semantic.breakpoint` tokens. Decide layout by the width that is really
/// available (window or parent constraints), never by device type.
enum ZWindowClass {
  compact,
  medium,
  expanded,
  large,
  extraLarge;

  static ZWindowClass of(double width) {
    if (width >= ZTokenBreakpoint.extraLarge) return extraLarge;
    if (width >= ZTokenBreakpoint.large) return large;
    if (width >= ZTokenBreakpoint.expanded) return expanded;
    if (width >= ZTokenBreakpoint.medium) return medium;
    return compact;
  }

  static ZWindowClass ofContext(BuildContext context) => of(MediaQuery.sizeOf(context).width);

  bool operator >=(ZWindowClass other) => index >= other.index;
}

/// Centres its child and limits the line length on tablets and desktop. On a phone it changes nothing.
class ZContentWidth extends StatelessWidget {
  const ZContentWidth({super.key, required this.child, this.maxWidth = readable});

  /// Forms and single-column reading.
  static const double readable = 560;

  /// Lists and dashboards.
  static const double wide = 960;

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Honours the system "remove animations" setting (Android) and "reduce motion" (iOS).
class ZReducedMotion {
  ZReducedMotion._();

  static bool of(BuildContext context) => MediaQuery.disableAnimationsOf(context);

  /// [duration], or zero when the user asked for less motion.
  static Duration duration(BuildContext context, [Duration duration = ZMotion.state]) =>
      of(context) ? Duration.zero : duration;
}
