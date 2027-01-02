import 'package:material_ui/material_ui.dart';

import '../ui/phone_queue.dart' show phoneQueue;
import 'control_domain.dart';
import 'control_phone_bar.dart';
import 'control_section.dart';

/// A part of a section that the phone frames draw as a page of its own: a back bar titled by the part instead of the
/// section's root bar.
typedef PhoneSubPage = ({String title, VoidCallback onBack});

/// Given by the phone shell to each section, so the open part can ask for its back bar.
class PhoneSubPageSlot extends InheritedWidget {
  const PhoneSubPageSlot({super.key, required this.page, required super.child});
  final ValueNotifier<PhoneSubPage?> page;

  /// Null outside the phone shell (wide layout, a screen pumped on its own).
  static ValueNotifier<PhoneSubPage?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PhoneSubPageSlot>()?.page;

  /// Tells the shell after the frame, as it cannot be rebuilt while its sections build.
  static void report(BuildContext context, ValueNotifier<PhoneSubPage?>? slot, PhoneSubPage? page) {
    if (slot == null || slot.value == page) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) slot.value = page;
    });
  }

  @override
  bool updateShouldNotify(PhoneSubPageSlot old) => page != old.page;
}

/// The phone shell's side of [PhoneSubPageSlot]: one page per section, its bar and Back.
class PhoneSubPages {
  final Map<ControlSection, ValueNotifier<PhoneSubPage?>> _pages = {};
  ValueNotifier<PhoneSubPage?> of(ControlSection section) => _pages.putIfAbsent(section, () => ValueNotifier(null));

  /// System Back leaves the open page, else does [otherwise]. [scaffold] is the phone one: null in the wide layout,
  /// which has no pages, and an open drawer is closed first.
  Future<void> back(ControlSection section, {required bool didPop, required ScaffoldState? scaffold, required Future<void> Function() otherwise}) async {
    final page = didPop || scaffold == null || scaffold.isDrawerOpen ? null : _pages[section]?.value;
    if (page == null) return otherwise();
    page.onBack();
  }

  void dispose() {
    for (final page in _pages.values) {
      page.dispose();
    }
  }
}

/// The back bar of [page], else the section's [root] bar.
PreferredSizeWidget phoneShellBar(BuildContext context, PhoneSubPage? page, PreferredSizeWidget root) =>
    page == null ? root : controlPhoneBackBar(context, title: page.title, onBack: page.onBack);

/// [reported] by the open section, else the section itself where the frames draw it as a page: Finance on a phone has
/// Back and no bell (Figma 127:286180).
PhoneSubPage? phoneSectionPage(
  BuildContext context,
  PhoneSubPage? reported, {
  required ControlDomain? domain,
  required ControlSection section,
  required String title,
  required VoidCallback onBack,
}) {
  if (reported != null) return reported;
  if (domain != null || section != ControlSection.finance || !phoneQueue(context)) return null;
  return (title: title, onBack: onBack);
}
