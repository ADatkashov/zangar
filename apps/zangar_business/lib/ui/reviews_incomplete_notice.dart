import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import 'strings.dart';

/// Shown above reviews when some of them could not be read, so a partial average is not taken as the whole.
class ReviewsIncompleteNotice extends StatelessWidget {
  const ReviewsIncompleteNotice({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final muted = ZangarColors.of(context).muted;
    return ZCard(
      key: const Key('reviews-partial'),
      onTap: onRetry,
      child: Row(children: [
        Icon(Icons.info_outline, color: muted),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(Strings.of(context)['reviewsPartial'])),
        Icon(Icons.refresh, color: muted),
      ]),
    );
  }
}

/// The full-screen state when no review could be shown: offline or failed, with a retry.
class ReviewsFailure extends StatelessWidget {
  const ReviewsFailure({super.key, required this.error, required this.keyPrefix, required this.onRetry});
  /// Null when single orders could not be read although the order list answered.
  final Object? error;
  final String keyPrefix;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (error != null && isOfflineError(error!)) {
      return BizOfflineState(
        key: Key('$keyPrefix-offline'),
        title: s['offlineTitle'],
        message: s['offlineStateBody'],
        retryLabel: s['retry'],
        onRetry: onRetry,
      );
    }
    return BizErrorState(
      key: Key('$keyPrefix-error'),
      title: s['reviewsFailed'],
      message: s['loadFailedBody'],
      retryLabel: s['retry'],
      onRetry: onRetry,
    );
  }
}
