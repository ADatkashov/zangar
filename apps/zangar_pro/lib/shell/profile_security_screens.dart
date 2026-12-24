import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_green_scaffold.dart';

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
    // Ref 73 rows (change password, phone confirmation, 2FA/biometric switches,
    // session list, sign-out everywhere) have no Pro identity contract fields:
    // sign-in is phone OTP only, the app stores no password, and the identity
    // SDK exposes no session list here - so only the real Passkey/devices
    // info rows are shown, restyled as separate cards. Nothing is faked.
    return ProfileGreenScaffold(
      title: s['securityScreenTitle'],
      light: true,
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['securityBody']),
          const SizedBox(height: ZSpace.md),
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

/// Passkey explanation page.
class ProfilePasskeyScreen extends StatelessWidget {
  const ProfilePasskeyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ProfileGreenScaffold(
      title: s['passkeyTitle'],
      subtitle: s['passkeySubtitle'],
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          // Ref 74 layout without invented data: the mock's key list, «Активно»
          // pill and add button need a passkey-registry API the SDK does not
          // expose, so the hero and the how-it-works card carry the honest copy.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: z.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.fingerprint,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Passkey', style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(s['passkeyHeroBody'], style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _TintedNote(title: s['passkeyHowTitle'], body: s['passkeyBody']),
        ],
      ),
    );
  }
}

/// The shield note closing refs 74 and 75: tinted card, icon disc, title and text.
class _TintedNote extends StatelessWidget {
  const _TintedNote({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: z.card,
            child: Icon(Icons.verified_user_outlined, color: z.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: ZSpace.xs),
                Text(body, style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
          _TintedNote(title: s['securityScreenTitle'], body: s['devicesBody']),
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
