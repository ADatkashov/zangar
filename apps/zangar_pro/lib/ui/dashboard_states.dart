import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty/invite.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'load_error_state.dart';
import 'pro_account_page.dart';
import 'pro_state_image.dart';
import 'restricted_state.dart';
import 'strings.dart';
import 'support_screen.dart';

/// V3.1 «Today loading» (frame 127:204332): the job card and three rows as quiet blocks while the first load runs.
class DashboardLoadingSkeleton extends StatelessWidget {
  const DashboardLoadingSkeleton({super.key});

  static Widget _block(Color c, {double? w, required double h, double r = 6}) =>
      Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)));

  @override
  Widget build(BuildContext context) {
    final c = ZangarColors.of(context).skeleton;
    return ExcludeSemantics(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, ZSpace.md),
        children: [
          _block(c, h: 132, r: 12),
          const SizedBox(height: ZSpace.lg),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.lg),
              child: Row(
                children: [
                  _block(c, w: 56, h: 56, r: 10),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(widthFactor: .72, child: _block(c, h: 14)),
                        const SizedBox(height: ZSpace.sm),
                        FractionallySizedBox(widthFactor: .46, child: _block(c, h: 12)),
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

/// Load failure other than offline and account states (frames 127:204390, 127:204415): the server fault has its own
/// words, the rest (e.g. an expired session) the neutral ones.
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
    return ProRetryState(
      key: const Key('dashboard-error'),
      icon: Icons.error_outline,
      title: s['loadFailedTitle'],
      body: s['loadFailedBody'],
      onRetry: onRetry,
    );
  }
}

/// Offline with nothing to show (frame 127:204440).
class DashboardOfflineState extends StatelessWidget {
  const DashboardOfflineState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProRetryState(
      key: const Key('dashboard-offline'),
      retryKey: const Key('dashboard-offline-retry'),
      icon: Icons.cloud_off_outlined,
      art: const ProStateImage.offline(),
      title: s['offlineTitle'],
      body: s['offlineBody'],
      onRetry: onRetry,
    );
  }
}

/// V3.1 «deactivated by company» (frame 127:203862): 403 `specialist_deactivated`.
class DashboardDeactivatedState extends StatelessWidget {
  const DashboardDeactivatedState({super.key, required this.api, this.onSignOut});

  final JobsApi api;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProAccountPage(
      key: const Key('account-deactivated'),
      icon: Icons.apartment_outlined,
      title: s['deactivatedTitle'],
      body: s['deactivatedBody'],
      bottom: [
        FilledButton(
          key: const Key('account-deactivated-support'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
          ),
          child: Text(s['openSupport'], textAlign: TextAlign.center),
        ),
        if (onSignOut case final signOut?) AccountSignOut(onSignOut: signOut),
      ],
    );
  }
}

/// V3.1 «waiting for company» (frame 127:203775): check again, or accept the company invitation (B13). The specialist
/// is not told a company name before the link exists, so the invitation frame's company row is absent.
class DashboardWaitingState extends StatelessWidget {
  const DashboardWaitingState({
    super.key,
    required this.api,
    required this.onAcceptInvite,
    required this.onCheckAgain,
    this.onSignOut,
  });

  final JobsApi api;
  final VoidCallback onAcceptInvite;
  final VoidCallback onCheckAgain;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProAccountPage(
      key: const Key('account-waiting'),
      icon: Icons.schedule,
      title: s['waitingLinkTitle'],
      body: s['waitingLinkBody'],
      bottom: [
        FilledButton(
          key: const Key('account-waiting-check'),
          onPressed: onCheckAgain,
          child: Text(s['checkLinkAgain'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('account-waiting-accept'),
          onPressed: onAcceptInvite,
          child: Text(s['acceptInvite'], textAlign: TextAlign.center),
        ),
        const BeautyInviteButton(),
        TextButton(
          key: const Key('account-waiting-support'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
          ),
          child: Text(s['contactSupport'], textAlign: TextAlign.center),
        ),
        if (onSignOut case final signOut?) AccountSignOut(onSignOut: signOut),
      ],
    );
  }
}

/// V3.1 «connected» (frame 127:203803): shown once when the company link has just appeared.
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
    return ProAccountPage(
      key: const Key('linked-success'),
      icon: Icons.check_circle_outline,
      title: s['linkedTitle'],
      body: s['linkedBody'].replaceAll('{name}', me.partnerName),
      bottom: [
        FilledButton(
          key: const Key('linked-continue'),
          onPressed: onContinue,
          child: Text(s['linkedContinue'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
