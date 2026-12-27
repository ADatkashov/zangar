import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Surfaces that may stay light in dark mode (widget runtimeType or key text).
/// Keep empty unless a real reference/brand reason exists; document it in
/// design/verification/pro/DARK_MODE.md.
const darkSurfaceAllowList = <String>[];

const _minSide = 24.0;
const _lightLuminance = 0.8;

bool _isLight(Color? c) =>
    c != null && c.a > 0.9 && c.computeLuminance() > _lightLuminance;

/// Golden-free dark-mode check: walks the rendered tree and reports every
/// sizeable opaque near-white background (Container/DecoratedBox/ColoredBox/
/// Material/Card). Call after pumping a screen with ThemeMode.dark.
List<String> scanLightSurfaces(WidgetTester t) {
  final out = <String>[];
  void visit(Element e) {
    final w = e.widget;
    Color? color;
    if (w is DecoratedBox && w.position == DecorationPosition.background) {
      final d = w.decoration;
      if (d is BoxDecoration) {
        color = d.color;
        final g = d.gradient;
        if (color == null && g is LinearGradient && g.colors.every(_isLight)) {
          color = g.colors.first;
        }
      }
    } else if (w is ColoredBox) {
      color = w.color;
    } else if (w is Material && w.type != MaterialType.transparency) {
      color = w.color;
    }
    if (_isLight(color)) {
      final ro = e.renderObject;
      if (ro is RenderBox && ro.hasSize && ro.attached) {
        final s = ro.size;
        if (s.width >= _minSide && s.height >= _minSide) {
          final where = e.debugGetCreatorChain(6).replaceAll('\n', ' ');
          if (!darkSurfaceAllowList.any(where.contains)) {
            out.add(
              'light surface $color ${s.width.round()}x${s.height.round()} in $where',
            );
          }
        }
      }
    }
    e.visitChildren(visit);
  }

  t.binding.rootElement!.visitChildren(visit);
  return out;
}
