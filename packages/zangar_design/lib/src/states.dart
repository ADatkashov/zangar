import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';
import 'tokens.dart';

/// Full-area message used for empty, error and offline states. Texts are passed in by the app (localised there).
class ZStateView extends StatelessWidget {
  const ZStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    // Scrollable and centred: never overflows in a small container or at 200% text scale.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: box.hasBoundedHeight ? box.maxHeight : 0,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: z.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          icon,
                          color: z.onPrimaryContainer,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(height: ZSpace.md),
                    Text(
                      title,
                      style: t.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    if (message != null) ...[
                      const SizedBox(height: ZSpace.sm),
                      Text(
                        message!,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: ZSpace.lg),
                      FilledButton(
                        onPressed: onAction,
                        child: Text(actionLabel!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ZEmptyState extends StatelessWidget {
  const ZEmptyState({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => ZStateView(
    icon: Icons.inbox_outlined,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

class ZErrorState extends StatelessWidget {
  const ZErrorState({
    super.key,
    required this.title,
    this.message,
    required this.retryLabel,
    required this.onRetry,
  });
  final String title;
  final String? message;
  final String retryLabel;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => ZStateView(
    icon: Icons.error_outline,
    title: title,
    message: message,
    actionLabel: retryLabel,
    onAction: onRetry,
  );
}

class ZOfflineState extends StatelessWidget {
  const ZOfflineState({
    super.key,
    required this.title,
    this.message,
    required this.retryLabel,
    required this.onRetry,
  });
  final String title;
  final String? message;
  final String retryLabel;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => ZStateView(
    icon: Icons.wifi_off,
    title: title,
    message: message,
    actionLabel: retryLabel,
    onAction: onRetry,
  );
}

/// Content is being fetched. The spinner is replaced by a static icon when the user asked for less motion.
class ZLoadingState extends StatelessWidget {
  const ZLoadingState({super.key, required this.label});

  /// Read by screen readers, for example "Loading orders". Localised by the app.
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(ZSpace.lg),
      child: Semantics(
        container: true,
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: ZReducedMotion.of(context)
              ? Icon(Icons.hourglass_empty, size: 32, color: ZangarColors.of(context).muted)
              : const CircularProgressIndicator(),
        ),
      ),
    ),
  );
}

/// The signed-in user may not see this. No retry: repeating the request cannot change the answer.
class ZPermissionDeniedState extends StatelessWidget {
  const ZPermissionDeniedState({super.key, required this.title, this.message, this.actionLabel, this.onAction});
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => ZStateView(
    icon: Icons.lock_outline,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// The session ended and the user has to sign in again. Keeping the intended destination is the app's job.
class ZSessionExpiredState extends StatelessWidget {
  const ZSessionExpiredState({
    super.key,
    required this.title,
    this.message,
    required this.signInLabel,
    required this.onSignIn,
  });
  final String title;
  final String? message;
  final String signInLabel;
  final VoidCallback onSignIn;
  @override
  Widget build(BuildContext context) => ZStateView(
    icon: Icons.history_toggle_off,
    title: title,
    message: message,
    actionLabel: signInLabel,
    onAction: onSignIn,
  );
}
