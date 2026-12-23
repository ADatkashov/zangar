import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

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
