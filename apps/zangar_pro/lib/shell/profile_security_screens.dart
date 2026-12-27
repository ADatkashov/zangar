import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_green_scaffold.dart';
import 'profile_passkey_screen.dart';

export 'profile_passkey_screen.dart' show ProfilePasskeyScreen;

/// Security page: the real passkey and devices info rows (sign-in is phone OTP only).
class ProfileSecurityScreen extends StatelessWidget {
  const ProfileSecurityScreen({super.key});

  Widget _securityCard(
    BuildContext context,
    Key key,
    IconData icon,
    String label,
    String subtitle,
    VoidCallback onTap,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: Icon(icon, color: z.primary, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: z.muted, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Ref 73 rows without a Pro identity contract (change password, phone
    // confirmation, the 2FA switch, the session list, sign-out everywhere) stay
    // absent: sign-in is phone OTP only, the app stores no password, and the
    // identity SDK exposes no session list here. The biometric switch of the
    // reference is the local app lock. Nothing is faked.
    return ProfileGreenScaffold(
      title: s['securityScreenTitle'],
      light: true,
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['securityBody']),
          const SizedBox(height: ZSpace.md),
          const DiagnosticsSetting(),
          const AppLockSetting(padding: EdgeInsets.only(bottom: ZSpace.sm)),
          _securityCard(
            context,
            const Key('security-passkey'),
            Icons.fingerprint,
            s['passkeyTitle'],
            s['passkeyRowSub'],
            () => _push(context, const ProfilePasskeyScreen()),
          ),
          const SizedBox(height: ZSpace.sm),
          _securityCard(
            context,
            const Key('security-devices'),
            Icons.devices_outlined,
            s['devicesTitle'],
            s['devicesRowSub'],
            () => _push(context, const ProfileDevicesScreen()),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// Devices page: this device is the only one the app can honestly show.
class ProfileDevicesScreen extends StatelessWidget {
  const ProfileDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProfileGreenScaffold(
      title: s['devicesTitle'],
      light: true,
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const _CurrentDeviceCard(),
          const SizedBox(height: ZSpace.md),
          TintedNote(title: s['securityScreenTitle'], body: s['devicesBody']),
        ],
      ),
    );
  }
}

/// Ref 75: the current device on a tinted card with a filled pill. Model name, location
/// and last activity need a sessions API, so only "this device" is shown.
class _CurrentDeviceCard extends StatelessWidget {
  const _CurrentDeviceCard();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('device-current'),
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.smartphone_outlined, color: scheme.primary, size: 40),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ZSpace.sm,
              runSpacing: ZSpace.xs,
              children: [
                Text(s['thisDevice'], style: t.titleMedium),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    color: scheme.primary,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    s['deviceCurrent'],
                    style: t.labelMedium?.copyWith(color: scheme.onPrimary),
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
