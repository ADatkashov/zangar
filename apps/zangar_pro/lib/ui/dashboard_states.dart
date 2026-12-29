import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty/invite.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_account_page.dart';
import 'pro_chrome.dart';
import 'load_error_state.dart';
import 'strings.dart';
import 'support_screen.dart';

/// Ref 88: rounded hero block with a pill bar, four icon tiles with captions, then list rows on
/// soft cards (thumbnail + three bars) while the first load runs.
class DashboardLoadingSkeleton extends StatelessWidget {
  const DashboardLoadingSkeleton({super.key});

  static Widget _block(Color c, {double? w, required double h, double r = 10}) =>
      Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)));

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final c = z.skeleton;
    return ExcludeSemantics(
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Container(
            height: 134,
            padding: const EdgeInsets.all(ZSpace.md),
            alignment: Alignment.bottomLeft,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(20)),
            child: _block(z.card.withValues(alpha: 0.5), w: 130, h: 16, r: 8),
          ),
          const SizedBox(height: ZSpace.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 4; i++)
                Column(
                  children: [
                    _block(c, w: 52, h: 52, r: 16),
                    const SizedBox(height: 8),
                    _block(c, w: 48, h: 10, r: 5),
                  ],
                ),
            ],
          ),
          const SizedBox(height: ZSpace.lg),
          for (var i = 0; i < 4; i++)
            Container(
              margin: const EdgeInsets.only(bottom: ZSpace.md),
              padding: const EdgeInsets.all(ZSpace.md),
              decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  _block(c, w: 64, h: 64, r: 14),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _block(c, h: 14, r: 7),
                        const SizedBox(height: ZSpace.sm),
                        _block(c, w: 100, h: 12, r: 6),
                        const SizedBox(height: ZSpace.sm),
                        _block(c, w: 56, h: 12, r: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Load failure other than offline and account states: ref 87 for a server fault,
/// the neutral retry page for the rest (e.g. an expired session).
class DashboardErrorState extends StatelessWidget {
  const DashboardErrorState({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e is JobsApiException && e.status >= 500) {
      return ProServerErrorState(
        key: const Key('dashboard-error'),
        retryKey: const Key('dashboard-error-retry'),
        onRetry: onRetry,
      );
    }
    final s = Strings.of(context);
    return ZErrorState(
      key: const Key('dashboard-error'),
      title: s['loadFailedTitle'],
      message: s['loadFailedBody'],
      retryLabel: s['retry'],
      onRetry: onRetry,
    );
  }
}

/// Offline state with a retry button.
class DashboardOfflineState extends StatelessWidget {
  const DashboardOfflineState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProCenteredState(
      key: const Key('dashboard-offline'),
      titleSize: 24,
      illustration: const ProOfflineStateIllustration(),
      title: s['offlineTitle'],
      message: s['offlineBody'],
      child: FilledButton.icon(
        key: const Key('dashboard-offline-retry'),
        onPressed: onRetry,
        icon: const Icon(Icons.refresh, size: 20),
        label: Text(s['retry']),
        style: FilledButton.styleFrom(
          minimumSize: const Size(300, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}

/// Reference 9: the company deactivated the specialist (403 `specialist_deactivated`). Full-screen
/// account page: stacked brand header, illustration, title, body, info card and the support button.
class DashboardDeactivatedState extends StatelessWidget {
  const DashboardDeactivatedState({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ProAccountPage(
      key: const Key('account-deactivated'),
      header: const ProStackedLockup(),
      illustration: const ProDeactivatedIllustration(),
      title: s['deactivatedTitle'],
      body: s['deactivatedBody'],
      extras: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(Icons.info_outline, color: z.primary, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  s['deactivatedInfo'],
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 17, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: [
        FilledButton.icon(
          key: const Key('account-deactivated-support'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
          ),
          icon: const Icon(Icons.headset_mic_outlined, size: 28),
          label: Text(s['contactSupport']),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ],
    );
  }
}

/// Waiting for the company link (ref 5): passive spinner, invite accept (B13) and support.
class DashboardWaitingState extends StatelessWidget {
  const DashboardWaitingState({
    super.key,
    required this.api,
    required this.onAcceptInvite,
  });

  final JobsApi api;
  final VoidCallback onAcceptInvite;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ProAccountPage(
      key: const Key('account-waiting'),
      header: ProLockup(ink: z.ink),
      illustration: const ProWaitingIllustration(),
      title: s['waitingLinkTitle'],
      body: s['waitingLinkBody'],
      extras: [
        const SizedBox(height: 14),
        Center(
          child: SizedBox(
            width: 56,
            height: 56,
            child: CustomPaint(painter: DashboardWaitingArcPainter()),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
          s['waitingLinkNote'],
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 18, height: 1.3, color: z.ink.withValues(alpha: 0.86)),
          textAlign: TextAlign.center,
        )),
        const SizedBox(height: 18),
        // The B13 invite accept stays reachable above the support plate
        // (the mock shows only the passive spinner state).
        FilledButton(
          key: const Key('account-waiting-accept'),
          onPressed: onAcceptInvite,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(s['acceptInvite']),
        ),
        const BeautyInviteButton(),
      ],
      bottom: [
        GestureDetector(
          key: const Key('account-waiting-support'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.headset_mic_outlined, color: z.primary, size: 36),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['supportHelpTitle'],
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: z.ink),
                      ),
                      Text(
                        s['supportContactLink'],
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: z.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: z.ink, size: 30),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Static spinner arc of ref 5 (the mock shows a frozen arc; an animated indicator
/// would also never let pumpAndSettle-style hosts settle).
class DashboardWaitingArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = ProPalette.accent;
    final rect = Offset.zero & size;
    canvas.drawArc(rect.deflate(3), -0.6, 4.4, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ref 6: the just-linked success page (wordmark, handshake medallion, company card, continue).
/// The mock's «Проверенная компания» row is omitted: ProMe carries no company-verification
/// field, so the card shows the connected company name only.
class DashboardLinkedSuccess extends StatelessWidget {
  const DashboardLinkedSuccess({
    super.key,
    required this.me,
    required this.onContinue,
  });

  final ProMe me;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ProAccountPage(
      key: const Key('linked-success'),
      topInset: 14,
      header: ProWordmarkLockup(ink: z.ink),
      illustration: SizedBox(
        width: 250,
        height: 230,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 220,
              height: 200,
              decoration: BoxDecoration(
                color: z.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
            ),
            Icon(Icons.handshake_outlined, color: z.primary, size: 120),
            Positioned(
              top: 0,
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                child: const Icon(Icons.check, color: Colors.white, size: 36),
              ),
            ),
          ],
        ),
      ),
      title: s['linkedTitle'],
      body: s['linkedBody'],
      extras: [
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: z.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: z.outline),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.apartment_outlined, color: z.primary, size: 34),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me.partnerName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: z.primary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s['companyConnected'],
                            style: t.bodyMedium?.copyWith(fontSize: 17, color: z.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: [
        FilledButton(
          key: const Key('linked-continue'),
          onPressed: onContinue,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            textStyle: t.labelLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(s['linkedContinue'], overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 10),
              const Icon(Icons.arrow_forward, size: 28),
            ],
          ),
        ),
      ],
    );
  }
}
