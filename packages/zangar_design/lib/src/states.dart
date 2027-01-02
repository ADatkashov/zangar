import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';
import 'tokens.dart';
import 'v31_icons.dart';
import 'v31_states.dart';
import 'v31_theme.dart';

/// Full-area message used for empty, error and offline states. Texts are passed in by the app (localised there).
/// Under `zangarV31Theme` it is drawn as `V3/State` ([ZV31State]) when the V3.1 set has its icon.
class ZStateView extends StatelessWidget {
  const ZStateView({super.key, required this.icon, required this.title, this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  ZV31State? _v31() {
    final shown = onAction == null ? null : actionLabel;
    // Error, offline and no access carry the quieter, outlined retry button.
    ZV31State retry(ZV31Glyph glyph) =>
        ZV31State.offline(title: title, body: message, action: shown, onAction: onAction, glyph: glyph);
    if (icon == Icons.error_outline) {
      return ZV31State.error(title: title, body: message, action: shown, onAction: onAction);
    }
    if (icon == Icons.wifi_off || icon == Icons.cloud_off_outlined) return retry(ZV31Glyph.wifiOff);
    if (icon == Icons.lock_outline) return retry(ZV31Glyph.lock);
    final glyph = <IconData, ZV31Glyph>{
      Icons.inbox_outlined: ZV31Glyph.inbox,
      Icons.description_outlined: ZV31Glyph.clipboard,
      Icons.group_outlined: ZV31Glyph.team,
      Icons.visibility_outlined: ZV31Glyph.eye,
      Icons.chat_bubble_outline: ZV31Glyph.chat,
      Icons.hourglass_empty: ZV31Glyph.clock,
    }[icon];
    if (glyph == null) return null;
    return ZV31State.empty(title: title, body: message, action: shown, onAction: onAction, glyph: glyph);
  }

  /// Scrollable and centred: never overflows in a small container or at 200% text scale.
  Widget _framed(Widget child) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.hasBoundedHeight ? box.maxHeight : 0),
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: child),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).extension<ZV31>() != null) {
      final v31 = _v31();
      if (v31 != null) return _framed(v31);
    }
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    // Scrollable and centred: never overflows in a small container or at 200% text scale.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.hasBoundedHeight ? box.maxHeight : 0),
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
                        decoration: BoxDecoration(color: z.primaryContainer, shape: BoxShape.circle),
                        child: Icon(icon, color: z.onPrimaryContainer, size: 28),
                      ),
                    ),
                    const SizedBox(height: ZSpace.md),
                    Text(title, style: t.titleMedium, textAlign: TextAlign.center),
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
                      FilledButton(onPressed: onAction, child: Text(actionLabel!)),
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
  const ZEmptyState({super.key, required this.title, this.message, this.actionLabel, this.onAction});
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
  const ZErrorState({super.key, required this.title, this.message, required this.retryLabel, required this.onRetry});
  final String title;
  final String? message;
  final String retryLabel;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) =>
      ZStateView(icon: Icons.error_outline, title: title, message: message, actionLabel: retryLabel, onAction: onRetry);
}

class ZOfflineState extends StatelessWidget {
  const ZOfflineState({super.key, required this.title, this.message, required this.retryLabel, required this.onRetry});
  final String title;
  final String? message;
  final String retryLabel;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) =>
      ZStateView(icon: Icons.wifi_off, title: title, message: message, actionLabel: retryLabel, onAction: onRetry);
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
