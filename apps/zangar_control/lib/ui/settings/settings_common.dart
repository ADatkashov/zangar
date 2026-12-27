import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/wire_strings.dart';
import '../strings.dart';
import '../wire_errors.dart';

/// A pushed settings screen: app bar with back, one scrolling column of at most 920 px.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.all(ZSpace.md),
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
    if (e == null) {
      return const ZSkeleton(key: Key('settings-loading'), height: 120);
    }
    final s = Strings.of(context);
    return ZErrorState(
      key: const Key('settings-error'),
      title: s['dirFailed'],
      message: wireErrorText(context, e),
      retryLabel: s['retry'],
      onRetry: onRetry,
    );
  }
}

ZStatusKind integrationStatusKind(String status) => switch (status) {
  'connected' => ZStatusKind.success,
  'sandbox' => ZStatusKind.pending,
  _ => ZStatusKind.neutral,
};

/// Server timestamp in the operator's time zone; an absent or unreadable value stays an honest dash.
String serverStamp(Object? iso) {
  final t = iso is String ? DateTime.tryParse(iso) : null;
  return t == null ? '—' : wireStamp(t);
}
