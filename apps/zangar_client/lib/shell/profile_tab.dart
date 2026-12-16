import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZHomeColors, ZHomeScale, zHomeText;

import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../config.dart';
import '../favorites/favorites_api.dart';
import '../favorites/favorites_screen.dart';
import '../orders/order_sheets.dart' show LavenderPill;
import '../orders/orders_widgets.dart' show GradientPill;
import '../payments/payment_methods_screen.dart';
import '../security/security_api.dart';
import '../security/security_screen.dart';
import '../payments/payments_api.dart';
import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'addresses_screen.dart';
import 'edit_profile_screen.dart';
import 'guest_profile.dart';
import 'scope.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import 'support_screen.dart';
import 'user_profile.dart';

/// Ref 45: sign-out asks first. Only an explicit confirmation clears the local account data and
/// signs out; dismissing the dialog keeps the session untouched. Shared by the profile tab and
/// the settings hub (ref 34) so both logout paths behave identically.
Future<void> showLogoutConfirmation(BuildContext context, AuthController controller) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => const _LogoutDialog(),
  );
  if (ok != true || !context.mounted) return;
  final scope = ShellScope.of(context);
  scope.profile.clear();
  scope.notifications.clear();
  scope.support.clear();
  await scope.addresses.clear(); // the next person on a shared phone must not see these
  await controller.logout();
}

/// Ref 45: white rounded card, red-tinted exit tile, centered copy, gradient «Выйти» and lavender «Отмена».
class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = ZHomeScale.unitFor(MediaQuery.sizeOf(context).width.clamp(0, 480).toDouble());
    double p(double v) => v * u;
    return Dialog(
      backgroundColor: c.card,
      insetPadding: EdgeInsets.symmetric(horizontal: p(40)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p(48))),
      child: Padding(
        padding: EdgeInsets.fromLTRB(p(40), p(44), p(40), p(40)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: p(150), height: p(150), decoration: BoxDecoration(color: const Color(0x1AE5484D), borderRadius: BorderRadius.circular(p(40))), child: Icon(Icons.logout_rounded, size: p(80), color: const Color(0xFFD7263D))),
          SizedBox(height: p(30)),
          Text(s['logoutTitle'], textAlign: TextAlign.center, style: zHomeText(size: p(40), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: p(14)),
          Text(s['logoutBody'], textAlign: TextAlign.center, style: zHomeText(size: p(28), color: c.hint, height: 1.35)),
          SizedBox(height: p(36)),
          SizedBox(width: double.infinity, child: GradientPill(key: const Key('logout-confirm'), label: s['logoutConfirm'], onPressed: () => Navigator.of(context).pop(true))),
          SizedBox(height: p(18)),
          SizedBox(width: double.infinity, child: LavenderPill(key: const Key('logout-cancel'), label: s['cancel'], onPressed: () => Navigator.of(context).pop(false))),
        ]),
      ),
    );
  }
}

/// The name/surname edit sheet, shared by the profile identity row and the settings person card.
Future<void> showNameEditSheet(BuildContext context, UserProfile profile) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NameForm(profile: profile),
    );

/// Account hub: addresses, settings, support, sign-out. Shows no tokens and no personal data.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.controller, this.onOpenOrders});
  final AuthController controller;

  /// Switches the shell to the orders tab (the "My orders" row).
  final VoidCallback? onOpenOrders;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  AuthController get controller => widget.controller;
  bool _autoOpened = false;

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  PaymentsApi _paymentsApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is PaymentsApi ? api as PaymentsApi : const NotConnectedPaymentsApi();
  }

  FavoritesApi _favoritesApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is FavoritesApi ? api as FavoritesApi : const NotConnectedFavoritesApi();
  }

  Future<void> _logout(BuildContext context) => showLogoutConfirmation(context, controller);

  Future<void> _editName(BuildContext context, UserProfile profile) => showNameEditSheet(context, profile);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final t = c.lastRefreshOk;
    final hh = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return ListenableBuilder(
      listenable: c,
      // Guest Mode: signed-out (or expired) users get the invitation profile, never a forced sign-in form.
      builder: (context, _) => c.phase != SignInPhase.signedIn
          ? GuestProfileScreen(controller: c)
          : RefBackdrop(
              child: SafeArea(
                bottom: false,
                child: ListView(
                  key: const Key('profile-list'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _ProfileTitleBar(onSettings: () => _push(context, SettingsScreen(controller: c))),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: ShellScope.of(context).profile,
                      builder: (context, _) {
                        final profile = ShellScope.of(context).profile;
                        if (!_autoOpened && profile.needsCompletion) {
                          // First signed-in visit without a name: offer the completion form once (post-login registration).
                          _autoOpened = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!context.mounted || c.phase != SignInPhase.signedIn || !profile.needsCompletion) return;
                            _editName(context, profile);
                          });
                        }
                        return _IdentityRow(name: profile.fullName, onTap: () => _push(context, EditProfileScreen(profile: profile)));
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _QuickTile(key: const Key('menu-favorites'), icon: Icons.favorite_border_rounded, label: s['favTitle'], onTap: () => _push(context, FavoritesScreen(api: _favoritesApi(context))))),
                      const SizedBox(width: 10),
                      Expanded(child: _QuickTile(key: const Key('menu-addresses'), icon: Icons.location_on_outlined, label: s['myAddresses'], onTap: () => _push(context, const AddressesScreen()))),
                      const SizedBox(width: 10),
                      Expanded(child: _QuickTile(key: const Key('menu-payments'), icon: Icons.credit_card_rounded, label: s['paymentMethods'], onTap: () => _push(context, PaymentMethodsScreen(api: _paymentsApi(context))))),
                    ]),
                    const SizedBox(height: 14),
                    ListenableBuilder(
                      listenable: ShellScope.of(context).settings,
                      builder: (context, _) {
                        final settings = ShellScope.of(context).settings;
                        return RefGroup(rows: [
                          if (widget.onOpenOrders != null) RefRow(key: const Key('menu-orders'), icon: Icons.checklist_rounded, label: s['orTitle'], onTap: widget.onOpenOrders!),
                          RefRow(key: const Key('menu-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
                          RefRow(
                            key: const Key('menu-security'),
                            icon: Icons.verified_user_outlined,
                            label: s['secTitle'],
                            onTap: () {
                              final api = CheckoutScope.of(context).api;
                              final securityApi = api is SecurityApi ? api as SecurityApi : const NotConnectedSecurityApi();
                              _push(context, SecurityScreen(api: securityApi));
                            },
                          ),
                          RefRow(key: const Key('menu-language'), icon: Icons.language_rounded, label: s['language'], value: s['langName'], onTap: () => _push(context, SettingsScreen(controller: c))),
                          RefRow(
                            key: const Key('menu-theme'),
                            icon: Icons.dark_mode_outlined,
                            label: s['profThemeRow'],
                            value: switch (settings.themeMode) {
                              ThemeMode.light => s['themeNameLight'],
                              ThemeMode.dark => s['themeNameDark'],
                              ThemeMode.system => s['themeNameSystem'],
                            },
                            onTap: () => _push(context, SettingsScreen(controller: c)),
                          ),
                        ]);
                      },
                    ),
                    const SizedBox(height: 14),
                    RefGroup(rows: [RefRow(key: const Key('logout'), icon: Icons.logout_rounded, label: s['profLogoutRow'], danger: true, chevron: false, onTap: () => _logout(context))]),
                    const SizedBox(height: 12),
                    if (t != null) Center(child: Text('${s['refreshedAt']} $hh', key: const Key('refreshed'), style: refText(context, size: 12, weight: FontWeight.w500, color: ZHomeColors.of(context).hint))),
                    if (c.refreshFailed) Center(child: Text(s['refreshFailed'], key: const Key('refresh-failed'), style: refText(context, size: 12, weight: FontWeight.w500, color: ZHomeColors.of(context).hint))),
                    Center(
                      child: TextButton(
                        key: const Key('refresh'),
                        onPressed: c.refreshing ? null : c.refreshNow,
                        child: Text(c.refreshing ? s['refreshing'] : s['refresh'], style: refText(context, size: 13, weight: FontWeight.w700, color: ZHomeColors.of(context).accent)),
                      ),
                    ),
                    if (AppConfig.environmentLabel.isNotEmpty)
                      Center(child: Text('${s['env']}: ${AppConfig.environmentLabel}', style: refText(context, size: 12, weight: FontWeight.w500, color: ZHomeColors.of(context).hint))),
                  ],
                ),
              ),
            ),
    );
  }
}

/// "Профиль" title with the notification bell (real unread count) and the settings gear.
class _ProfileTitleBar extends StatelessWidget {
  const _ProfileTitleBar({required this.onSettings});
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final scope = ShellScope.of(context);
    return Row(children: [
      Expanded(child: Semantics(header: true, child: Text(s['profile'], style: refText(context, size: 21, weight: FontWeight.w800, height: 1.2)))),
      ListenableBuilder(
        listenable: scope.notifications,
        builder: (context, _) => IconButton(
          key: const Key('profile-bell'),
          tooltip: s['notifications'],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
          icon: Stack(clipBehavior: Clip.none, children: [
            Icon(Icons.notifications_none_rounded, size: 24, color: c.ink),
            if (scope.notifications.unread > 0) Positioned(right: 1, top: 0, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle))),
          ]),
        ),
      ),
      IconButton(key: const Key('menu-settings'), tooltip: s['settings'], onPressed: onSettings, icon: Icon(Icons.settings_outlined, size: 24, color: c.ink)),
    ]);
  }
}

class _IdentityRow extends StatelessWidget {
  const _IdentityRow({required this.name, required this.onTap});
  final String? name;
  final VoidCallback onTap;

  String get _initials {
    final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return InkWell(
      key: const Key('profile-card'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8B6CFF), Color(0xFF4A22E0)])),
              child: _initials.isEmpty ? const Icon(Icons.person_rounded, size: 36, color: Colors.white) : Text(_initials, style: refText(context, size: 26, weight: FontWeight.w800, color: Colors.white)),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.card, width: 2)),
                child: const Icon(Icons.edit_rounded, size: 12, color: Colors.white),
              ),
            ),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name == null || name!.isEmpty ? s['profileNameAdd'] : name!, key: const Key('signed-in'), maxLines: 2, overflow: TextOverflow.ellipsis, style: refText(context, size: 18, weight: FontWeight.w800, height: 1.2)),
              const SizedBox(height: 2),
              Text(name == null || name!.isEmpty ? s['profileNamePrompt'] : s['signedInTitle'], style: refText(context, size: 12, weight: FontWeight.w500, color: c.hint)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, size: 24, color: c.ink),
        ]),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return RefCard(
      onTap: onTap,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 22, color: c.accent),
          const SizedBox(height: 6),
          Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: refText(context, size: 11.5, weight: FontWeight.w600, height: 1.15)),
        ]),
      ),
    );
  }
}

class _NameForm extends StatefulWidget {
  const _NameForm({required this.profile});
  final UserProfile profile;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  late final _name = TextEditingController(text: widget.profile.displayName ?? '');
  late final _surname = TextEditingController(text: widget.profile.surname ?? '');
  bool _failed = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await widget.profile.save(_name.text, surname: _surname.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s['profileNamePrompt'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('profile-name'),
            controller: _name,
            autofocus: true,
            maxLength: UserProfile.maxLength,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: s['profileNameLabel']),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('profile-surname'),
            controller: _surname,
            maxLength: UserProfile.maxLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _busy ? null : _save(),
            decoration: InputDecoration(labelText: s['profileSurnameLabel']),
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: Text(s['profileNameFailed'], key: const Key('profile-name-failed'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          FilledButton(key: const Key('profile-name-save'), onPressed: _busy ? null : _save, child: Text(s['save'])),
        ]),
      ),
    );
  }
}
