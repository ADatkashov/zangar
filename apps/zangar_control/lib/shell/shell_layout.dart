import 'package:material_ui/material_ui.dart';

/// True when the Control shell shows its compact layout (AppBar with the section title, bottom navigation): narrower
/// than the shell's wide breakpoint (960 dp) or with a large text scale. Section pages hide their own title there,
/// because the AppBar already carries it. Mirrors the `wide` condition in `ControlShell`.
bool isShellCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 960 ||
    MediaQuery.textScalerOf(context).scale(16) > 20;

/// Subtitle line budget for section headers: two lines normally (no ellipsis on a phone), one when the user enlarges
/// the text so far that the fixed header would eat the list's room.
int sectionSubtitleLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 20 ? 1 : 2;

/// Says that the shell already shows the page title above, so a screen does not repeat it.
class ShellTitle extends InheritedWidget {
  const ShellTitle({super.key, required super.child});

  static bool above(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellTitle>() != null;

  @override
  bool updateShouldNotify(ShellTitle oldWidget) => false;
}
