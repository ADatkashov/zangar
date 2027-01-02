import 'package:material_ui/material_ui.dart';

/// What the desktop top bar shows for an open page instead of the section's title. [onBack] is null for a part of a
/// section, which has nothing to go back to.
typedef ShellPageEntry = ({String title, VoidCallback? onBack, Key? backKey});

/// The entry of one section; remembers being disposed, as a page may leave after its shell.
class ShellPageNotifier extends ValueNotifier<ShellPageEntry?> {
  ShellPageNotifier() : super(null);
  bool disposed = false;

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

/// The notifiers of a shell's sections, by the key of each section's navigator.
class ShellPages {
  final Map<Key?, ShellPageNotifier> _all = {};

  ShellPageNotifier of(Key? navigator) => _all.putIfAbsent(navigator, ShellPageNotifier.new);

  void dispose() {
    for (final page in _all.values) {
      page.dispose();
    }
  }
}

/// Given by the desktop shell above the sections' navigators; a page finds its section by the navigator it is in.
class ShellPageSlot extends InheritedWidget {
  const ShellPageSlot({super.key, required this.pages, required super.child});
  final ShellPages pages;

  static ShellPageNotifier? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellPageSlot>()?.pages.of(Navigator.maybeOf(context)?.widget.key);

  @override
  bool updateShouldNotify(ShellPageSlot old) => pages != old.pages;
}

/// The V3.1 full pages are named by the top bar and draw no header of their own. [builder] gets true when the shell
/// has taken the [title]; elsewhere (phone, a screen on its own) it gets false and draws its own header. With [back]
/// the page must be a pushed one and the top bar gets its Back; a null [title] takes nothing.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key, required this.title, required this.builder, this.back = true, this.backKey});
  final String? title;
  final bool back;
  final Key? backKey;
  final Widget Function(BuildContext context, bool inShell) builder;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  ShellPageNotifier? _slot;
  ShellPageEntry? _mine;

  void _back() => Navigator.of(context).maybePop();

  @override
  void dispose() {
    final slot = _slot;
    final mine = _mine;
    if (slot != null && mine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!slot.disposed && slot.value == mine) slot.value = null;
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slot = _slot = ShellPageSlot.maybeOf(context);
    final route = ModalRoute.of(context);
    final title = widget.title;
    final takes = slot != null && title != null && (!widget.back || route != null && !route.isFirst);
    final current = route?.isCurrent ?? true;
    final next = takes && current ? (title: title, onBack: widget.back ? _back : null, backKey: widget.backKey) : null;
    final previous = _mine;
    if (next != previous) {
      _mine = next;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (slot == null || slot.disposed) return;
        if (next != null) {
          if (mounted) slot.value = next;
        } else if (slot.value == previous) {
          slot.value = null;
        }
      });
    }
    return widget.builder(context, takes);
  }
}
