import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import 'profile_green_scaffold.dart';
import 'profile_passkey_screen.dart';
import 'profile_widgets.dart';

export 'profile_passkey_screen.dart' show ProfilePasskeyScreen;

/// Security page: the real passkey and devices info rows (sign-in is phone OTP only).
class ProfileSecurityScreen extends StatelessWidget {
  const ProfileSecurityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Ref 73 rows without a Pro identity contract (change password, phone
    // confirmation, the 2FA switch, the session list, sign-out everywhere) stay
    // absent: sign-in is phone OTP only, the app stores no password, and the
    // identity SDK exposes no session list here. The biometric switch of the
    // reference is the local app lock. Nothing is faked.
    return ProfileGreenScaffold(
      title: s['securityAccountTitle'],
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          ProfileMenuRow(
            key: const Key('security-passkey'),
            icon: Icons.fingerprint,
            label: s['passkeyTitle'],
            subtitle: s['passkeyRowSub'],
            onTap: () => _push(context, const ProfilePasskeyScreen()),
          ),
          ProfileMenuRow(
            key: const Key('security-devices'),
            icon: Icons.devices_outlined,
            label: s['devicesTitle'],
            subtitle: s['devicesRowSub'],
            onTap: () => _push(context, const ProfileDevicesScreen()),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [DiagnosticsSetting(), AppLockSetting(padding: EdgeInsets.only(top: ZSpace.sm))],
            ),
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
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          // Model name, location and last activity need a sessions API, so only «this device» is shown.
          ProfileMenuRow(
            key: const Key('device-current'),
            icon: Icons.smartphone_outlined,
            label: s['thisDevice'],
            subtitle: s['deviceSession'],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, 0),
            child: ProNotice(s['devicesBody']),
          ),
        ],
      ),
    );
  }
}
