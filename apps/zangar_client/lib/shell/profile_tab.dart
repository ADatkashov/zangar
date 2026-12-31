import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZHomeColors, zHomeText;

import '../account/account_scope.dart';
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

/// Profile (V3.1 "Profile · Light RU", 127:104268): who you are, then your history and places, then help. Sign-out,
/// language, theme and security are in settings only.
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
        final profile = ShellScope.of(context).profile;
        return ColoredBox(
          color: ZHomeColors.of(context).page,
          child: SafeArea(
            bottom: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Semantics(header: true, child: Text(s['profile'], style: zHomeText(size: 30, weight: FontWeight.w700, color: ZHomeColors.of(context).ink, height: 1.2))),
              ),
              Expanded(
                child: ListView(
                  key: const Key('profile-list'),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  children: [
                    ListenableBuilder(
                      listenable: profile,
                      builder: (context, _) {
                        _maybeRegister(context, profile);
                        return ProfileIdentity(profile: profile, onTap: () => _push(context, EditProfileScreen(profile: profile)));
                      },
                    ),
                    const SizedBox(height: 10),
                    _activityGroup(context),
                    const SizedBox(height: 10),
                    _serviceGroup(context),
                    // Not on the V3.1 reference: a direction's own entries and the referral programme stay reachable.
                    const SizedBox(height: 10),
                    for (final m in VerticalScope.of(context).modules) ...m.profileRows(context),
                    if (growthApiOf(context) case final growth?) ReferralEntry(api: growth),
                  ],
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  /// Wallet and ZANGAR Plus have no backend and promo codes are not applied to payments yet, so none of them has a row
  /// (docs/production/client/BLOCKERS.md).
  Widget _activityGroup(BuildContext context) {
    final s = Strings.of(context);
    return AccountCard(children: [
      if (widget.onOpenOrders != null) AccountRow(key: const Key('menu-orders'), icon: Icons.inbox_outlined, label: s['orTitle'], onTap: widget.onOpenOrders!),
      AccountRow(key: const Key('menu-favorites'), icon: Icons.favorite_border_rounded, label: s['favTitle'], onTap: () => _push(context, FavoritesScreen(api: _favoritesApi(context)))),
      AccountRow(key: const Key('menu-addresses'), icon: Icons.location_on_outlined, label: s['myAddresses'], onTap: () => _push(context, const AddressesScreen())),
      // Saved cards exist only in online mode; direct mode keeps the history of what was paid.
      PaymentConfigBuilder(
        api: paymentsApiOf(context),
        builder: (context, config) => AccountRow(
          key: const Key('menu-payments'),
          icon: config.savedCards ? Icons.credit_card_outlined : Icons.account_balance_wallet_outlined,
          label: config.savedCards ? s['paymentMethods'] : s['paymentHistory'],
          onTap: () => _push(context, config.savedCards ? PaymentMethodsScreen(api: paymentsApiOf(context)) : PaymentHistoryScreen(api: paymentsApiOf(context), payScreen: _payScreen(paymentsApiOf(context)))),
        ),
      ),
      AccountRow(key: const Key('menu-reviews'), icon: Icons.star_border_rounded, label: s['accReviews'], onTap: () => _push(context, MyReviewsScreen(api: accountApiOf(context)))),
    ]);
  }

  Widget _serviceGroup(BuildContext context) {
    final s = Strings.of(context);
    final notifications = ShellScope.of(context).notifications;
    final directionUnread = VerticalScope.of(context).unread;
    return AccountCard(children: [
      ListenableBuilder(
        listenable: notifications,
        builder: (context, _) => AccountRow(key: const Key('menu-notifications'), icon: Icons.notifications_none_rounded, label: s['notifications'], dot: notifications.unread + directionUnread > 0, onTap: () => _push(context, const NotificationsScreen())),
      ),
      AccountRow(key: const Key('menu-support'), icon: Icons.help_outline_rounded, label: s['support'], onTap: () => _push(context, const SupportScreen())),
      AccountRow(key: const Key('menu-settings'), icon: Icons.settings_outlined, label: s['settings'], onTap: () => _push(context, SettingsScreen(controller: controller))),
    ]);
  }
}

Widget Function(PaymentIntent) _payScreen(PaymentsApi api) => (p) => paymentScreenFor(api, p);
