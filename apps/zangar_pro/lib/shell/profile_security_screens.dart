import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_green_scaffold.dart';
import 'profile_passkey_screen.dart';
import 'profile_widgets.dart';

export 'profile_passkey_screen.dart' show ProfilePasskeyScreen;

/// Security page: the real passkey and devices info rows (sign-in is phone OTP only).
class ProfileSecurityScreen extends StatelessWidget {
  const ProfileSecurityScreen({super.key});

  Widget _securityCard(Key key, IconData icon, String label, String subtitle, VoidCallback onTap) => ProfileMenuCard(
    children: [ProfileMenuRow(key: key, icon: icon, label: label, subtitle: subtitle, subtitleLines: 2, onTap: onTap)],
  );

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
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['securityBody']),
          const SizedBox(height: ZSpace.md),
          const DiagnosticsSetting(),
          const AppLockSetting(padding: EdgeInsets.only(bottom: ZSpace.sm)),
          _securityCard(
            const Key('security-passkey'),
            Icons.fingerprint,
            s['passkeyTitle'],
            s['passkeyRowSub'],
            () => _push(context, const ProfilePasskeyScreen()),
          ),
          const SizedBox(height: ZSpace.sm),
          _securityCard(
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
