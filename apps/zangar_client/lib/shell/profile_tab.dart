import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../config.dart';
import '../favorites/favorites_api.dart';
import '../favorites/favorites_screen.dart';
import '../payments/payment_methods_screen.dart';
import '../security/security_api.dart';
import '../security/security_screen.dart';
import '../payments/payments_api.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'addresses_screen.dart';
import 'guest_profile.dart';
import 'scope.dart';
import 'settings_screen.dart';
import 'support_screen.dart';
import 'user_profile.dart';

/// Account hub: addresses, settings, support, sign-out. Shows no tokens and no personal data.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.controller});
  final AuthController controller;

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

  /// Ref 45: sign-out asks first. Only an explicit confirmation clears the local account data and
  /// signs out; dismissing the dialog keeps the session untouched.
  Future<void> _logout(BuildContext context) async {
    final s = Strings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['logoutTitle']),
        content: Text(s['logoutBody']),
        actions: [
          TextButton(key: const Key('logout-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
          FilledButton(key: const Key('logout-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['logoutConfirm'])),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final scope = ShellScope.of(context);
    scope.profile.clear();
    scope.notifications.clear();
    scope.support.clear();
    await scope.addresses.clear(); // the next person on a shared phone must not see these
    await controller.logout();
  }

  Future<void> _editName(BuildContext context, UserProfile profile) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _NameForm(profile: profile),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final t = c.lastRefreshOk;
    final hh = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return ListenableBuilder(
      listenable: c,
      // Guest Mode: signed-out (or expired) users get the invitation profile, never a forced sign-in form.
      builder: (context, _) => c.phase != SignInPhase.signedIn
          ? GuestProfileScreen(controller: c)
          : ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['profile'], style: theme.textTheme.headlineSmall),
          const SizedBox(height: ZSpace.md),
          ListenableBuilder(
            listenable: ShellScope.of(context).profile,
            builder: (context, _) {
              final profile = ShellScope.of(context).profile;
              final name = profile.fullName;
              if (!_autoOpened && profile.needsCompletion) {
                // First signed-in visit without a name: offer the completion form once (post-login registration).
                _autoOpened = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _editName(context, profile);
                });
              }
              return ZCard(
                key: const Key('profile-card'),
                onTap: () => _editName(context, profile),
                child: Row(children: [
                  CircleAvatar(radius: 26, backgroundColor: z.primaryContainer, child: Icon(Icons.person, color: z.onPrimaryContainer)),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name ?? s['profileNameAdd'], key: const Key('signed-in'), style: theme.textTheme.titleLarge),
                      Text(name == null ? s['profileNamePrompt'] : s['signedInTitle'], style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
                    ]),
                  ),
                  Icon(Icons.edit_outlined, color: z.muted),
                ]),
              );
            },
          ),
          const SizedBox(height: ZSpace.md),
          _MenuTile(key: const Key('menu-addresses'), icon: Icons.location_on_outlined, label: s['addresses'], onTap: () => _push(context, const AddressesScreen())),
          _MenuTile(key: const Key('menu-payments'), icon: Icons.payments_outlined, label: s['paymentMethods'], onTap: () => _push(context, PaymentMethodsScreen(api: _paymentsApi(context)))),
          _MenuTile(key: const Key('menu-favorites'), icon: Icons.favorite_border, label: s['favTitle'], onTap: () => _push(context, FavoritesScreen(api: _favoritesApi(context)))),
          _MenuTile(key: const Key('menu-security'), icon: Icons.shield_outlined, label: s['secTitle'], onTap: () {
            final api = CheckoutScope.of(context).api;
            final securityApi = api is SecurityApi ? api as SecurityApi : const NotConnectedSecurityApi();
            _push(context, SecurityScreen(api: securityApi));
          }),
          _MenuTile(key: const Key('menu-settings'), icon: Icons.settings_outlined, label: s['settings'], onTap: () => _push(context, SettingsScreen(controller: c))),
          _MenuTile(key: const Key('menu-support'), icon: Icons.support_agent_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
          const SizedBox(height: ZSpace.lg),
          if (t != null) Text('${s['refreshedAt']} $hh', key: const Key('refreshed')),
          if (c.refreshFailed) Text(s['refreshFailed'], key: const Key('refresh-failed')),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('refresh'),
            onPressed: c.refreshing ? null : c.refreshNow,
            child: Text(c.refreshing ? s['refreshing'] : s['refresh']),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('logout'),
            onPressed: () => _logout(context),
            child: Text(s['logout']),
          ),
          const SizedBox(height: ZSpace.lg),
          if (AppConfig.environmentLabel.isNotEmpty)
            Text('${s['env']}: ${AppConfig.environmentLabel}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ZCard(
        onTap: onTap,
        child: Row(children: [
          Icon(icon, color: z.primary),
          const SizedBox(width: ZSpace.md),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
          Icon(Icons.chevron_right, color: z.muted),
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
