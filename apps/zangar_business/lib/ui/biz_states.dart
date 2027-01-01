import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'v31_work_theme.dart';

// The shared V3.1 states (BZ-V3-180 to 191) placed the way the Business frames place them: at the top of the area,
// scrollable, on the work theme.

class _BizStateFrame extends StatelessWidget {
  const _BizStateFrame(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: SingleChildScrollView(
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: child),
      ),
    ),
  );
}

class BizEmptyState extends StatelessWidget {
  const BizEmptyState({super.key, required this.title, this.message, this.actionLabel, this.onAction});
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _BizStateFrame(
    ZV31State.empty(title: title, body: message, action: onAction == null ? null : actionLabel, onAction: onAction),
  );
}

class BizErrorState extends StatelessWidget {
  /// Without [retryLabel] the screen puts the retry elsewhere (frame 191: the bottom bar).
  const BizErrorState({super.key, required this.title, this.message, this.retryLabel, this.onRetry});
  final String title;
  final String? message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) =>
      _BizStateFrame(ZV31State.error(title: title, body: message, action: retryLabel, onAction: onRetry));
}

class BizOfflineState extends StatelessWidget {
  const BizOfflineState({super.key, required this.title, this.message, required this.retryLabel, required this.onRetry});
  final String title;
  final String? message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) =>
      _BizStateFrame(ZV31State.offline(title: title, body: message, action: retryLabel, onAction: onRetry));
}

/// The server refused the role (403): repeating the request cannot change the answer, so there is no retry.
class BizNoAccessState extends StatelessWidget {
  const BizNoAccessState({super.key, this.message});

  /// The refusal in the words of the screen; without it the frame's text.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return _BizStateFrame(ZV31State.noAccess(title: s['noAccessTitle'], body: message ?? s['noAccessBody']));
  }
}

/// A first load: the still skeleton instead of a spinner.
class BizLoading extends StatelessWidget {
  const BizLoading({super.key, this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 8)});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: ZV31Skeleton(label: Strings.of(context)['loading']),
    ),
  );
}

/// The warning block of frames 187 and 190.
class BizBanner extends StatelessWidget {
  const BizBanner({super.key, required this.glyph, required this.title, required this.body});
  final ZV31Glyph glyph;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusThumb)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              ZV31Icon(glyph, size: 20, color: z.warningFg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: ZV31Text.captionStrong.copyWith(color: z.warningFg)),
                    Text(body, style: ZV31Text.caption.copyWith(color: z.warningFg)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frame 187: the connection is gone and the screen keeps what it read at [readAt].
class BizStaleBanner extends StatelessWidget {
  const BizStaleBanner(this.readAt, {super.key});
  final DateTime readAt;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final time = TimeOfDay.fromDateTime(readAt);
    var when = MaterialLocalizations.of(context).formatTimeOfDay(time, alwaysUse24HourFormat: true);
    if (!DateUtils.isSameDay(readAt, CityTime.now())) {
      when = '${MaterialLocalizations.of(context).formatShortMonthDay(readAt)}, $when';
    }
    return BizBanner(glyph: ZV31Glyph.wifiOff, title: s['staleTitle'], body: s['staleBody'].replaceAll('{time}', when));
  }
}
