import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../config.dart';
import '../marketing/consent_screen.dart';
import '../payments/payment_methods_screen.dart';
import '../payments/payments_api.dart';
import '../security/security_api.dart';
import '../security/security_screen.dart';
import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import 'addresses_screen.dart';
import 'edit_profile_screen.dart';
import 'notifications_screen.dart';
import '../legal/delete_account_screen.dart';
import '../legal/legal_screen.dart';
import 'logout_confirmation.dart';
import 'language_settings_screen.dart';
import 'preference_widgets.dart';
import 'theme_settings_screen.dart';
import 'scope.dart';
import 'support_screen.dart';

export 'language_settings_screen.dart';
export 'theme_settings_screen.dart';

/// Settings hub (ref 34): person card, grouped navigation rows, language/theme pickers,
/// support, about, sign-out. Theme and language apply immediately and are remembered on
/// this phone. Elements the contract cannot support are absent, never faked: the phone
/// line (no phone field — PII decision). Delete-account (ref 47) files a request; there is no deletion endpoint.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AuthController controller;

  PaymentsApi _paymentsApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is PaymentsApi ? api as PaymentsApi : const NotConnectedPaymentsApi();
  }
  SecurityApi _securityApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is SecurityApi ? api as SecurityApi : const NotConnectedSecurityApi();
  }
  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
    return parts.map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final settings = ShellScope.of(context).settings;
    final profile = ShellScope.of(context).profile;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  settingsHeader(context, s['settings']),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: settings,
                      builder: (context, _) => ListView(
                        key: const Key('settings'),
                        padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                        children: [
                          ListenableBuilder(
                            listenable: profile,
                            builder: (context, _) {
                              final name = profile.fullName;
                              if (name == null || name.isEmpty) return const SizedBox.shrink();
                              return Container(
                                key: const Key('settings-person'),
                                margin: EdgeInsets.only(bottom: u(28)),
                                decoration: BoxDecoration(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(u(24)),
                                  border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(u(24)),
                                  onTap: () => _push(context, EditProfileScreen(profile: profile)),
                                  child: Padding(
                                    padding: EdgeInsets.all(u(22)),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: u(110),
                                          height: u(110),
                                          decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
                                          child: Center(child: Text(_initials(name), style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.accent))),
                                        ),
                                        SizedBox(width: u(24)),
                                        Expanded(
                                          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                                        ),
                                        Icon(Icons.chevron_right_rounded, size: u(44), color: c.hint),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          RefGroup(rows: [
                            RefRow(key: const Key('settings-notifications'), icon: Icons.notifications_none_rounded, label: s['notifications'], onTap: () => _push(context, const NotificationsScreen())),
                            if (PushSettingsScreen.available())
                              RefRow(key: const Key('settings-notification-settings'), icon: Icons.tune_rounded, label: pushSettingsTitle(s.lang), onTap: () => _push(context, PushSettingsScreen(service: PushService.active!, languageCode: s.lang))),
                            RefRow(key: const Key('settings-marketing'), icon: Icons.campaign_outlined, label: s['mktRow'], onTap: () => _push(context, MarketingConsentScreen(api: consentApiOf(context)))),
                            RefRow(key: const Key('settings-addresses'), icon: Icons.location_on_outlined, label: s['myAddresses'], onTap: () => _push(context, const AddressesScreen())),
                            RefRow(key: const Key('settings-payments'), icon: Icons.credit_card_rounded, label: s['paymentMethods'], onTap: () => _push(context, PaymentMethodsScreen(api: _paymentsApi(context)))),
                            RefRow(key: const Key('settings-security'), icon: Icons.verified_user_outlined, label: s['secTitle'], onTap: () => _push(context, SecurityScreen(api: _securityApi(context)))),
                            RefRow(key: const Key('settings-devices'), icon: Icons.devices_outlined, label: s['secDevices'], onTap: () => _push(context, SecurityScreen(api: _securityApi(context)))),
                            RefRow(
                              key: const Key('settings-language-row'),
                              icon: Icons.language_rounded,
                              label: s['language'],
                              value: s['langName'],
                              onTap: () => _push(context, const LanguageSettingsScreen()),
                            ),
                            RefRow(
                              key: const Key('settings-theme-row'),
                              icon: Icons.dark_mode_outlined,
                              label: s['theme'],
                              value: switch (settings.themeMode) {
                                ThemeMode.light => s['themeNameLight'],
                                ThemeMode.dark => s['themeNameDark'],
                                ThemeMode.system => s['themeNameSystem'],
                              },
                              onTap: () => _push(context, const ThemeSettingsScreen()),
                            ),
                          ]),
                          ..._aboutAndAccount(context, u),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    );
  }

  List<Widget> _aboutAndAccount(BuildContext context, double Function(double) u) {
    final s = Strings.of(context);
    return [
      SizedBox(height: u(24)),
      RefGroup(rows: [
        RefRow(key: const Key('settings-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
        RefRow(key: const Key('settings-terms'), icon: Icons.description_outlined, label: s['legalTermsTitle'], onTap: () => LegalScreen.open(context, LegalDoc.terms)),
        RefRow(key: const Key('settings-privacy'), icon: Icons.privacy_tip_outlined, label: s['legalPrivacyTitle'], onTap: () => LegalScreen.open(context, LegalDoc.privacy)),
        RefRow(
          key: const Key('settings-about'),
          icon: Icons.info_outline_rounded,
          label: s['aboutApp'],
          value: AppConfig.environmentLabel.isEmpty ? null : AppConfig.environmentLabel,
          onTap: () => _showAbout(context),
        ),
      ]),
      SizedBox(height: u(28)),
      RefGroup(rows: [
        RefRow(
          key: const Key('settings-logout'),
          icon: Icons.logout_rounded,
          label: s['profLogoutRow'],
          danger: true,
          chevron: false,
          onTap: () => showLogoutConfirmation(context, controller),
        ),
        RefRow(key: const Key('settings-delete-account'), icon: Icons.delete_outline_rounded, label: s['delRow'], danger: true, onTap: () => _push(context, const DeleteAccountScreen())),
      ]),
    ];
  }

  void _showAbout(BuildContext context) {
    final s = Strings.of(context);
    final env = AppConfig.environmentLabel;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['aboutApp']),
        content: Text(env.isEmpty ? 'ZANGAR' : '${s['version']}: $env'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['cancel'])),
        ],
      ),
    );
  }
}
