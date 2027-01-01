import 'package:material_ui/material_ui.dart';

import '../jobs/jobs_api.dart';
import '../shell/profile_sheets.dart';
import 'pro_account_page.dart';
import 'pro_v31.dart';
import 'strings.dart';
import 'support_screen.dart';

/// V3.1 «restricted» (frame 127:203842): temporarily restricted specialist account (403 `account_restricted`, ADR-011).
/// Support stays available for a restricted account by design (SupportService), so the button always works. A retry
/// re-reads the profile in case the restriction was already lifted.
class RestrictedState extends StatelessWidget {
  const RestrictedState({super.key, required this.api, required this.onRetry, this.onSignOut});

  final JobsApi api;
  final VoidCallback onRetry;

  /// Null where the state is shown inside a tab of a signed-in shell that has its own way out.
  final VoidCallback? onSignOut;

  Future<void> _openSupport(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProAccountPage(
      key: const Key('account-restricted'),
      icon: Icons.lock_outline,
      title: s['restrictedTitle'],
      body: s['restrictedBody'],
      extras: [
        const SizedBox(height: 20),
        ProNotice(s['restrictedHelpBody'], title: s['restrictedHelpTitle']),
      ],
      bottom: [
        FilledButton(
          key: const Key('account-restricted-support'),
          onPressed: () => _openSupport(context),
          child: Text(s['openSupport'], textAlign: TextAlign.center),
        ),
        TextButton(key: const Key('account-restricted-retry'), onPressed: onRetry, child: Text(s['retry'])),
        if (onSignOut case final signOut?) AccountSignOut(onSignOut: signOut),
      ],
    );
  }
}

/// «Выйти» under an account state: the account has nothing else to open, so this is its way to another number.
class AccountSignOut extends StatelessWidget {
  const AccountSignOut({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => TextButton(
    key: const Key('account-sign-out'),
    onPressed: () async {
      if (await confirmProfileSignOut(context)) onSignOut();
    },
    child: Text(Strings.of(context)['signOut']),
  );
}
