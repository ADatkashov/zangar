import 'package:flutter/widgets.dart';

import 'launcher.dart';

/// Provides the app's [MapsLauncher]. Put it above the app's Navigator so pushed routes see it.
class MapsScope extends InheritedWidget {
  const MapsScope({super.key, required this.launcher, required super.child});

  final MapsLauncher launcher;

  static final MapsLauncher _fallback = MapsLauncher();

  /// The scoped launcher, or a shared one without persistence (widget tests, isolated screens).
  static MapsLauncher of(BuildContext context) => context.getInheritedWidgetOfExactType<MapsScope>()?.launcher ?? _fallback;

  @override
  bool updateShouldNotify(MapsScope oldWidget) => oldWidget.launcher != launcher;
}
