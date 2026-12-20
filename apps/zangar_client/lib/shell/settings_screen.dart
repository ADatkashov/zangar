import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../config.dart';
import '../marketing/consent_api.dart';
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
import 'profile_tab.dart' show showLogoutConfirmation;
import 'scope.dart';
import 'support_screen.dart';

/// Settings hub (ref 34): person card, grouped navigation rows, language/theme pickers,
/// support, about, sign-out. Theme and language apply immediately and are remembered on
/// this phone. Elements the contract cannot support are absent, never faked: the phone
/// line (no phone field — PII decision) and delete-account (legal decision, ref 47).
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

  ConsentApi _consentApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is ConsentApi ? api as ConsentApi : const NotConnectedConsentApi();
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
                  _centeredHeader(context, s['settings']),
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
                                  borderRadius: BorderRadius.circular(u(32)),
                                  border: Border.all(color: c.cardBorder, width: 1.2),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(u(32)),
                                  onTap: () => _push(context, EditProfileScreen(profile: profile)),
                                  child: Padding(
                                    padding: EdgeInsets.all(u(28)),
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
                            RefRow(key: const Key('settings-marketing'), icon: Icons.campaign_outlined, label: s['mktRow'], onTap: () => _push(context, MarketingConsentScreen(api: _consentApi(context)))),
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
                          SizedBox(height: u(24)),
                          RefGroup(rows: [
                            RefRow(key: const Key('settings-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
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
                          ]),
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

/// Centered title header (refs 33/34): back at left, balanced spacer at right.
Widget _centeredHeader(BuildContext context, String title) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Padding(
    padding: EdgeInsets.fromLTRB(u(14), u(14), u(14), u(8)),
    child: Row(
      children: [
        Semantics(
          button: true,
          label: Strings.of(context)['detailsBack'],
          child: InkWell(
            key: const Key('checkout-back'),
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: SizedBox(width: u(96), height: u(96), child: Icon(Icons.arrow_back_rounded, size: u(54), color: c.accent)),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.15),
          ),
        ),
        SizedBox(width: u(96)),
      ],
    ),
  );
}

/// Radio ring of the language/theme option cards (refs 35/37): violet ring + dot when
/// selected, empty ring otherwise. Selection is local until «Сохранить».
Widget _radioRing(BuildContext context, bool selected) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Container(
    width: u(52),
    height: u(52),
    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? c.accent : c.hint, width: 2.5)),
    child: selected ? Center(child: Container(width: u(26), height: u(26), decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle))) : null,
  );
}

/// Language selection (ref 35): globe medallion, intro, one card per language with a
/// code tile (flags→letter tiles: deterministic without emoji fonts), native name +
/// subtitle, radio; local selection applied by the pinned Save button.
class LanguageSettingsScreen extends StatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  State<LanguageSettingsScreen> createState() => _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends State<LanguageSettingsScreen> {
  static const _options = [
    ('kk', 'Қазақша', 'Қолданбаның тілі', Color(0xFF00AFCA)),
    ('ru', 'Русский', 'Язык приложения', Color(0xFFD52B1E)),
    ('en', 'English', 'App language', Color(0xFF3C3B6E)),
  ];

  String? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= Strings.of(context).sdkLocale;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final settings = ShellScope.of(context).settings;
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
                  _centeredHeader(context, s['languageTitle']),
                  Expanded(
                    child: ListView(
                      key: const Key('language-settings'),
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                      children: [
                        Center(
                          child: Container(
                            width: u(170),
                            height: u(170),
                            decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(48))),
                            child: Icon(Icons.language_rounded, size: u(92), color: c.accent),
                          ),
                        ),
                        SizedBox(height: u(32)),
                        Text(s['langIntro'], textAlign: TextAlign.center, style: zHomeText(size: u(29), color: c.hint, height: 1.4)),
                        SizedBox(height: u(40)),
                        for (final (code, name, sub, tileColor) in _options) ...[
                          Semantics(
                            button: true,
                            selected: _selected == code,
                            label: name,
                            child: InkWell(
                              key: Key('set-lang-$code'),
                              borderRadius: BorderRadius.circular(u(32)),
                              onTap: () => setState(() => _selected = code),
                              child: Container(
                                padding: EdgeInsets.all(u(28)),
                                decoration: BoxDecoration(
                                  color: _selected == code ? c.accent.withValues(alpha: 0.08) : c.card,
                                  borderRadius: BorderRadius.circular(u(32)),
                                  border: Border.all(color: _selected == code ? c.accent : c.cardBorder, width: _selected == code ? 1.8 : 1.2),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: u(96),
                                      height: u(72),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(color: tileColor, borderRadius: BorderRadius.circular(u(16))),
                                      child: Text(code.toUpperCase(), style: zHomeText(size: u(30), weight: FontWeight.w800, color: Colors.white)),
                                    ),
                                    SizedBox(width: u(24)),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                                          SizedBox(height: u(4)),
                                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(27), color: c.hint)),
                                        ],
                                      ),
                                    ),
                                    _radioRing(context, _selected == code),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: u(22)),
                        ],
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: RefGradientButton(
                        buttonKey: const Key('language-save'),
                        label: s['saveChoice'],
                        onPressed: _selected == null
                            ? null
                            : () {
                                settings.setLanguage(_selected!);
                                Navigator.of(context).maybePop();
                              },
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
}

/// Theme selection (ref 37, list variant): one large card per theme with a drawn
/// phone preview, name + description, radio; local selection applied by Save.
/// The multi-service preview tiles of ref 36 are a future vertical — out of scope.
class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  ThemeMode? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= ShellScope.of(context).settings.themeMode;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final settings = ShellScope.of(context).settings;
    final options = [
      (ThemeMode.light, s['themeLight'], s['themeDescLight'], const Key('theme-light'), false, false),
      (ThemeMode.dark, s['themeDark'], s['themeDescDark'], const Key('theme-dark'), true, false),
      (ThemeMode.system, s['themeSystem'], s['themeDescSystem'], const Key('theme-system'), false, true),
    ];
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
                  _centeredHeader(context, s['theme']),
                  Expanded(
                    child: ListView(
                      key: const Key('theme-settings'),
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                      children: [
                        Text(s['themeIntro'], textAlign: TextAlign.center, style: zHomeText(size: u(29), color: c.hint, height: 1.4)),
                        SizedBox(height: u(36)),
                        for (final (mode, name, desc, key, dark, split) in options) ...[
                          Semantics(
                            button: true,
                            selected: _selected == mode,
                            label: name,
                            child: InkWell(
                              key: key,
                              borderRadius: BorderRadius.circular(u(36)),
                              onTap: () => setState(() => _selected = mode),
                              child: Container(
                                padding: EdgeInsets.all(u(28)),
                                decoration: BoxDecoration(
                                  color: _selected == mode ? c.accent.withValues(alpha: 0.08) : c.card,
                                  borderRadius: BorderRadius.circular(u(36)),
                                  border: Border.all(color: _selected == mode ? c.accent : c.cardBorder, width: _selected == mode ? 1.8 : 1.2),
                                ),
                                child: Row(
                                  children: [
                                    _ThemePreview(dark: dark, split: split),
                                    SizedBox(width: u(28)),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
                                          SizedBox(height: u(8)),
                                          Text(desc, style: zHomeText(size: u(28), color: c.hint, height: 1.35)),
                                        ],
                                      ),
                                    ),
                                    _radioRing(context, _selected == mode),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: u(24)),
                        ],
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: RefGradientButton(
                        buttonKey: const Key('theme-save'),
                        label: s['saveChoice'],
                        onPressed: _selected == null
                            ? null
                            : () {
                                settings.setTheme(_selected!);
                                Navigator.of(context).maybePop();
                              },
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
}

/// Mini phone preview of a theme (ref 37): sparkle mark + skeleton rows, light/dark/split.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.dark, required this.split});

  final bool dark;
  final bool split;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final bar = dark ? const Color(0xFF3A3648) : const Color(0xFFE9E4F8);
    final decoration = split
        ? BoxDecoration(
            gradient: const LinearGradient(
              colors: [Colors.white, Colors.white, Color(0xFF14121F), Color(0xFF14121F)],
              stops: [0, 0.5, 0.5, 1],
            ),
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(color: const Color(0xFF14142B), width: 2),
          )
        : BoxDecoration(
            color: dark ? const Color(0xFF14121F) : Colors.white,
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(color: const Color(0xFF14142B), width: 2),
          );
    return Container(
      width: u(150),
      height: u(230),
      padding: EdgeInsets.all(u(16)),
      decoration: decoration,
      child: Column(
        children: [
          ZangarSparkleMark(size: u(48)),
          SizedBox(height: u(18)),
          for (var i = 0; i < 3; i++) ...[
            Row(
              children: [
                Container(width: u(24), height: u(24), decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(u(8)))),
                SizedBox(width: u(12)),
                Expanded(child: Container(height: u(17), decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(u(9))))),
                Icon(Icons.chevron_right_rounded, size: u(22), color: bar),
              ],
            ),
            SizedBox(height: u(14)),
          ],
        ],
      ),
    );
  }
}
