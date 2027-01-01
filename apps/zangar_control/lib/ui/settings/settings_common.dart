import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/wire_strings.dart';
import '../strings.dart';
import '../wire_errors.dart';
import 'v31_parts.dart';

/// A pushed settings screen: app bar with back, one scrolling column of at most 920 px.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => v31Scope(
    (context) => Scaffold(
      backgroundColor: ZV31.of(context).bg,
      appBar: AppBar(title: Text(title)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg),
            children: [
              for (final c in children)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZSpace.md),
                  child: c,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Loading placeholder, or the localized failure with a retry.
class SettingsPending extends StatelessWidget {
  const SettingsPending({
    super.key,
    required this.error,
    required this.onRetry,
  });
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
