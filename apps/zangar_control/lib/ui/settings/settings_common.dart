import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../shell/control_phone_bar.dart';
import '../../shell/control_phone_nav.dart';
import '../../shell/header_brand.dart';
import '../../shell/nested_body.dart';
import '../../shell/shell_layout.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/wire_strings.dart';
import '../strings.dart';
import '../wire_errors.dart';
import 'v31_parts.dart';

/// The phone shell's bell and bottom tabs, carried to a screen pushed over the shell: the frames keep both there
/// (9615:422295, 9615:422308, 9615:422321). Absent on the wide layout, where the screen opens inside the section.
class SettingsChrome extends InheritedWidget {
  const SettingsChrome({super.key, required this.nav, required this.bell, required super.child});

  final ControlPhoneNav nav;
  final NotificationsBell? bell;

  /// [screen] with the chrome of the shell around [context], or unchanged when there is no phone shell there.
  static Widget around(BuildContext context, Widget screen) {
    // From a settings page the shell has no tabs to look at; the page already carries them.
    final open = context.findAncestorWidgetOfExactType<SettingsChrome>();
    if (open != null) return SettingsChrome(nav: open.nav, bell: open.bell, child: screen);
    final shell = context.findRootAncestorStateOfType<ScaffoldState>()?.widget;
    final nav = shell?.bottomNavigationBar;
    final bar = shell?.appBar;
    if (nav is! ControlPhoneNav) return screen;
    final bell = bar is AppBar ? bar.actions?.whereType<NotificationsBell>().firstOrNull : null;
    return SettingsChrome(nav: nav, bell: bell, child: screen);
  }

  /// Opens [screen] with that chrome; the route tells the shell to take its own tabs away.
  static Future<void> push(BuildContext context, Widget screen) {
    final page = around(context, screen);
    final own = page is SettingsChrome ? const RouteSettings(name: ownTabsRoute) : null;
    return Navigator.of(context).push(MaterialPageRoute<void>(settings: own, builder: (_) => page));
  }

  static SettingsChrome? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SettingsChrome>();

  @override
  bool updateShouldNotify(SettingsChrome old) => nav != old.nav || bell != old.bell;
}

/// The settings screens drop their cards for the flat rows of the phone frames below this width.
bool settingsPhone(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// A screen pushed from the shell: app bar with back. Over the phone shell it keeps the shell's title bar, bell and
/// bottom tabs instead.
class SubpageScaffold extends StatelessWidget {
  const SubpageScaffold({super.key, required this.title, required this.body, this.isDirty, this.back = false, this.footer});
  final String title;
  final Widget body;

  /// Over the phone shell: the back arrow with the centred title (frames 9647:596998, 9647:597301) instead of the
  /// title with the bell.
  final bool back;

  /// Pinned under the scrolling body, over the bottom tabs.
  final Widget? footer;

  /// Unsaved input that a bottom tab must ask about; system Back is guarded by the screen itself.
  final bool Function()? isDirty;

  /// Leaves this screen, then lets the shell act on the tab or the bell.
  Future<void> _leave(BuildContext context, VoidCallback then) async {
    final navigator = Navigator.of(context);
    if ((isDirty?.call() ?? false) && await confirmDiscard(context) != true) return;
    navigator.pop();
    then();
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final chrome = isShellCompact(context) ? SettingsChrome.maybeOf(context) : null;
    final bell = chrome?.bell;
    return Scaffold(
      backgroundColor: ZV31.of(context).bg,
      appBar: chrome == null
          ? AppBar(title: Text(title))
          : back
          ? controlPhoneBackBar(context, title: title, onBack: () => Navigator.of(context).maybePop())
          : controlPhoneBar(
              context,
              title: title,
              bell: bell == null ? null : NotificationsBell(key: bell.key, feed: bell.feed, onPressed: () => _leave(context, bell.onPressed)),
            ),
      bottomNavigationBar: chrome == null ? null : ControlPhoneNav(tabs: chrome.nav.tabs, onSelected: (i) => _leave(context, () => chrome.nav.onSelected(i))),
      body: footer == null
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: body),
                SafeArea(
                  top: false,
                  child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: footer),
                ),
              ],
            ),
    );
  }
}

/// A pushed settings screen: one scrolling column of at most 920 px in a [SubpageScaffold]. On a phone the children
/// bring their own side padding ([SettingsInset]), so that rows and dividers run edge to edge.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.title, required this.children, this.isDirty, this.back = false, this.footer});
  final String title;
  final List<Widget> children;
  final bool Function()? isDirty;
  final bool back;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final phone = settingsPhone(context);
    return SubpageScaffold(
      title: title,
      isDirty: isDirty,
      back: back,
      footer: footer,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: phone ? const EdgeInsets.only(bottom: ZSpace.md) : const EdgeInsets.all(ZSpace.lg),
            children: [
              for (final c in children)
                Padding(
                  padding: EdgeInsets.only(bottom: phone ? ZSpace.xs : ZSpace.md),
                  child: c,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The side padding of a phone child that is not an edge-to-edge row.
class SettingsInset extends StatelessWidget {
  const SettingsInset({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => settingsPhone(context) ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child) : child;
}

/// The muted line above the rows of a phone frame.
class SettingsCaption extends StatelessWidget {
  const SettingsCaption(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
  );
}

/// `V3/ListRow` of the phone frames: title over muted lines, the value in words at the end.
class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, required this.title, this.lines = const [], this.value, this.onTap});
  final String title;
  final List<String> lines;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: V31ListRow(
        title: title,
        subtitle: lines.isEmpty ? null : lines.join('\n'),
        onTap: onTap,
        trailing: value == null
            ? null
            : ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                child: Text(
                  value!,
                  textAlign: TextAlign.end,
                  style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                ),
              ),
      ),
    );
  }
}

/// Loading placeholder, or the localized failure with a retry.
class SettingsPending extends StatelessWidget {
  const SettingsPending({super.key, required this.error, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    final s = Strings.of(context);
    return v31Scope(
      (context) => e == null
          ? ZV31Skeleton(key: const Key('settings-loading'), label: s['setSysTitle'], hero: false)
          : Center(
              child: ZV31State.error(
                key: const Key('settings-error'),
                title: s['dirFailed'],
                body: wireErrorText(context, e),
                action: s['retry'],
                onAction: onRetry,
              ),
            ),
    );
  }
}

/// Server timestamp in the operator's time zone; an absent or unreadable value stays an honest dash.
String serverStamp(Object? iso) {
  final t = iso is String ? DateTime.tryParse(iso) : null;
  return t == null ? '—' : wireStamp(t);
}
