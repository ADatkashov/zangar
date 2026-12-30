import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZHomeColors, zHomeText;

import '../account/account_scope.dart';
import '../account/avatar_sheet.dart';
import '../account/account_widgets.dart';
import '../account/profile_identity.dart';
import '../account/reviews_screen.dart';
import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../marketing/growth_api.dart';
import '../marketing/referral_screen.dart';
import '../favorites/favorites_api.dart';
import '../favorites/favorites_screen.dart';
import '../payments/payment_config.dart';
import '../payments/order_payment_entry.dart' show paymentScreenFor;
import '../payments/payment_history_screen.dart';
import '../payments/payments_api.dart';
import '../payments/payment_methods_screen.dart';
import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import 'addresses_screen.dart';
import '../legal/registration_screen.dart';
import 'edit_profile_screen.dart';
import 'guest_profile.dart';
import 'scope.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import 'support_screen.dart';
import 'user_profile.dart';
import '../verticals/vertical_module.dart';

export 'logout_confirmation.dart';

/// Profile (reference profile-2026-12-24): who you are, your places and your history. Sign-out, language, theme and
/// security are in settings only.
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

  FavoritesApi _favoritesApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is FavoritesApi ? api as FavoritesApi : const NotConnectedFavoritesApi();
  }

  /// First signed-in visit without a name: offer the completion form once (post-login registration).
  void _maybeRegister(BuildContext context, UserProfile profile) {
    if (_autoOpened || !profile.needsCompletion) return;
    _autoOpened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted || controller.phase != SignInPhase.signedIn || !profile.needsCompletion) return;
      _push(context, RegistrationScreen(profile: profile));
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    return ListenableBuilder(
      listenable: c,
      // Guest Mode: signed-out (or expired) users get the invitation profile, never a forced sign-in form.
      builder: (context, _) {
        if (c.phase != SignInPhase.signedIn) return GuestProfileScreen(controller: c);
        double p(double v) => accountPx(context, v);
        return RefBackdrop(
          child: SafeArea(
            bottom: false,
            child: ListView(
              key: const Key('profile-list'),
              padding: EdgeInsets.fromLTRB(p(24), p(44), p(24), p(40)),
              children: [
                _ProfileTitleBar(onSettings: () => _push(context, SettingsScreen(controller: c))),
                SizedBox(height: p(36)),
                ListenableBuilder(
                  listenable: ShellScope.of(context).profile,
                  builder: (context, _) {
                    final profile = ShellScope.of(context).profile;
                    _maybeRegister(context, profile);
                    return ProfileIdentity(profile: profile, onPhoto: () => showAvatarSheet(context, profile), onTap: () => _push(context, EditProfileScreen(profile: profile)));
                  },
                ),
                SizedBox(height: p(22)),
                RefGradientButton(
                  buttonKey: const Key('profile-edit'),
                  label: s['profileEditTitle'],
                  onPressed: () => _push(context, EditProfileScreen(profile: ShellScope.of(context).profile)),
                ),
                SizedBox(height: p(28)),
                for (final m in VerticalScope.of(context).modules) ...m.profileRows(context),
                _SectionTitle(s['profileMyData']),
                // Wallet and ZANGAR Plus of the reference have no backend yet, so they are not shown; promo codes are not
                // applied to payments yet, so their row is not shown either (docs/production/client/BLOCKERS.md).
                AccountCard(children: [
                  AccountRow(key: const Key('menu-favorites'), icon: Icons.favorite_border_rounded, label: s['favTitle'], onTap: () => _push(context, FavoritesScreen(api: _favoritesApi(context)))),
                  AccountRow(key: const Key('menu-addresses'), icon: Icons.location_on_outlined, label: s['myAddresses'], onTap: () => _push(context, const AddressesScreen())),
                  if (widget.onOpenOrders != null) AccountRow(key: const Key('menu-orders'), icon: Icons.event_note_outlined, label: s['orTitle'], onTap: widget.onOpenOrders!),
                  // Saved cards exist only in online mode; direct mode keeps the history of what was paid.
                  PaymentConfigBuilder(
                    api: paymentsApiOf(context),
                    builder: (context, config) => AccountRow(
                      key: const Key('menu-payments'),
                      icon: config.savedCards ? Icons.credit_card_outlined : Icons.receipt_long_outlined,
                      label: config.savedCards ? s['paymentMethods'] : s['paymentHistory'],
                      onTap: () => _push(context, config.savedCards ? PaymentMethodsScreen(api: paymentsApiOf(context)) : PaymentHistoryScreen(api: paymentsApiOf(context), payScreen: _payScreen(paymentsApiOf(context)))),
                    ),
                  ),
                  AccountRow(key: const Key('menu-reviews'), icon: Icons.star_border_rounded, label: s['accReviews'], onTap: () => _push(context, MyReviewsScreen(api: accountApiOf(context)))),
                ]),
                if (growthApiOf(context) case final growth?) ReferralEntry(api: growth),
                SizedBox(height: p(28)),
                _SectionTitle(s['supportSection']),
                AccountCard(children: [
                  AccountRow(key: const Key('menu-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "Профиль" title with the notification bell (the list of notifications, real unread count) and the settings gear.
class _ProfileTitleBar extends StatelessWidget {
  const _ProfileTitleBar({required this.onSettings});
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final scope = ShellScope.of(context);
    double p(double v) => accountPx(context, v);
    return Row(children: [
      SizedBox(width: p(18)),
      Expanded(child: Semantics(header: true, child: Text(s['profile'], style: zHomeText(size: p(52), weight: FontWeight.w800, color: c.ink, height: 1.2)))),
      ListenableBuilder(
        listenable: scope.notifications,
        builder: (context, _) => IconButton(
          key: const Key('profile-bell'),
          tooltip: s['notifications'],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
          icon: Stack(clipBehavior: Clip.none, children: [
            Icon(Icons.notifications_none_rounded, size: p(56), color: c.ink),
            if (scope.notifications.unread + VerticalScope.of(context).unread > 0) Positioned(right: 1, top: 0, child: Container(width: p(18), height: p(18), decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle))),
          ]),
        ),
      ),
      IconButton(key: const Key('menu-settings'), tooltip: s['settings'], onPressed: onSettings, icon: Icon(Icons.settings_outlined, size: p(56), color: c.ink)),
    ]);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: accountPx(context, 16)),
        child: Semantics(header: true, child: Text(title, style: zHomeText(size: accountPx(context, 36), weight: FontWeight.w800, color: ZHomeColors.of(context).ink))),
      );
}

Widget Function(PaymentIntent) _payScreen(PaymentsApi api) => (p) => paymentScreenFor(api, p);
