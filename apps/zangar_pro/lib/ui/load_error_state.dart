import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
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
    if (e is JobsApiException && e.offline) {
      return ZOfflineState(
        title: s['offlineTitle'],
        message: s['offlineBody'],
        retryLabel: s['retry'],
        onRetry: onRetry,
      );
    }
    return ZErrorState(
      title: s['loadFailedTitle'],
      message: s['loadFailedBody'],
      retryLabel: s['retry'],
      onRetry: onRetry,
    );
  }
}
