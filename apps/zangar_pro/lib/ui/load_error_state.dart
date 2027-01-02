import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_account_page.dart';
import 'pro_state_image.dart';
import 'strings.dart';

/// Call from a load's `catch` while mounted: a failed refresh keeps the [loaded] content and says so
/// in a snackbar. With nothing loaded yet it stays quiet, the full-page state covers that case.
void showRefreshFailed(BuildContext context, Object error, Object? loaded) {
  if (loaded == null) return;
  final offline = error is JobsApiException && error.offline;
  final text = Strings.of(context)[offline ? 'offlineTitle' : 'refreshFailed'];
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Full-page load failure with retry: offline (no network) is told apart from a server error;
/// no raw exception text is ever shown.
class ProLoadErrorState extends StatelessWidget {
  const ProLoadErrorState({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final e = error;
    final offline = e is JobsApiException && e.offline;
    return ProRetryState(
      icon: offline ? Icons.cloud_off_outlined : Icons.error_outline,
      art: offline ? const ProStateImage.offline() : null,
      title: s[offline ? 'offlineTitle' : 'loadFailedTitle'],
      body: s[offline ? 'offlineBody' : 'loadFailedBody'],
      onRetry: onRetry,
    );
  }
}

/// The server-side failure page of the home and orders tabs.
class ProServerErrorState extends StatelessWidget {
  const ProServerErrorState({
    super.key,
    required this.retryKey,
    required this.onRetry,
  });

  final Key retryKey;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProRetryState(
      retryKey: retryKey,
      icon: Icons.plumbing_outlined,
      art: const ProStateImage.serverError(),
      title: s['serverErrorTitle'],
      body: s['serverErrorBody'],
      onRetry: onRetry,
    );
  }
}

/// V3.1 load state (section 12): the state page with an outlined «Повторить» under the text.
class ProRetryState extends StatelessWidget {
  const ProRetryState({
    super.key,
    this.retryKey,
    required this.icon,
    this.art,
    required this.title,
    required this.body,
    required this.onRetry,
  });

  final Key? retryKey;
  final IconData icon;
  final Widget? art;
  final String title;
  final String body;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final v31 = Theme.of(context).extension<ZV31>() ??
        (Theme.of(context).brightness == Brightness.dark ? ZV31.workDark : ZV31.workLight);
    return ProAccountPage(
      icon: icon,
      art: art,
      title: title,
      body: body,
      extras: [
        const SizedBox(height: ZSpace.md),
        Center(
          child: FilledButton(
            key: retryKey,
            onPressed: onRetry,
            // Drawn outlined as in section 12; it stays the screen's one primary action.
            style: FilledButton.styleFrom(
              // 220 wide with the control border, as V3/State/Offline (127:204463).
              minimumSize: const Size(220, 48),
              backgroundColor: Colors.transparent,
              foregroundColor: ZangarColors.of(context).ink,
              side: BorderSide(color: v31.controlBorder),
            ),
            child: Text(Strings.of(context)['retry']),
          ),
        ),
      ],
    );
  }
}
