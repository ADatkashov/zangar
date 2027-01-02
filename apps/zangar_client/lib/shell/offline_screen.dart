import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart' show ContractUnavailable;
import '../home/home_controller.dart';
import '../ui/strings.dart';
import '../verticals/direction_closed.dart';

/// A transport failure: no HTTP status and not the unprovisioned seam.
bool isOfflineFailure(Object failure) => failure is! ContractUnavailable && failure is! BookingApiException && !isDirectionClosed(failure);

/// Home cannot be loaded at all: nothing earlier, nothing cached, and the server was not reached.
bool isOfflineBare(HomeController home) => home.data == null && home.snapshot == null && home.error != null && isOfflineFailure(home.error!);

/// Covers the shell, header and tab bar included, while Home is offline with nothing to show (V3.1 `127:104674`).
class OfflineCover extends StatelessWidget {
  const OfflineCover({super.key, required this.home, required this.active, required this.child});
  final HomeController home;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: home,
        child: child,
        builder: (context, child) {
          final covered = active && isOfflineBare(home);
          // The shell stays mounted underneath, so Retry keeps its state.
          return Stack(children: [
            ExcludeFocus(excluding: covered, child: ExcludeSemantics(excluding: covered, child: child)),
            if (covered) Positioned.fill(child: OfflineScreen(onRetry: home.refresh)),
          ]);
        },
      );
}

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key, required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    // The frame's pale peach disc; the dark theme has no such colour, so it takes the raised surface.
    final disc = Theme.of(context).brightness == Brightness.dark ? z.surfaceAlt : const Color(0xFFFBEEDF);
    return Material(
      key: const Key('home-error'),
      color: z.bg,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 188,
                      child: Stack(alignment: Alignment.center, children: [
                        DecoratedBox(decoration: BoxDecoration(color: disc.withValues(alpha: 0.55), shape: BoxShape.circle), child: const SizedBox.square(dimension: 188)),
                        DecoratedBox(decoration: BoxDecoration(color: disc, shape: BoxShape.circle), child: const SizedBox.square(dimension: 128)),
                        Positioned(top: 10, child: Image.asset('assets/offline/art.png', width: 168, height: 168)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text(s['offlineTitle'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
                  const SizedBox(height: 12),
                  Text(s['offlineBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 220, minHeight: 48),
                    child: OutlinedButton(key: const Key('home-retry'), onPressed: onRetry, child: Text(s['retry'])),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
