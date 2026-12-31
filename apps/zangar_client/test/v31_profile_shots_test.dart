import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/account/account_api.dart';
import 'package:zangar_client/checkout/checkout_api.dart' show PhotoUploader;
import 'package:zangar_client/marketing/consent_api.dart';
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogService;
import 'package:zangar_client/favorites/favorites_screen.dart';
import 'package:zangar_client/legal/delete_account_screen.dart';
import 'package:zangar_client/legal/legal_screen.dart';
import 'package:zangar_client/marketing/consent_screen.dart';
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_methods_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/security/security_api.dart';
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/shell/edit_profile_screen.dart';
import 'package:zangar_client/shell/settings_screen.dart';
import 'package:zangar_client/account/notification_settings_screen.dart';
import 'package:zangar_client/account/privacy_screen.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/shell/user_profile.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/verticals/vertical_module.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'favorites_test.dart' show FakeFavoritesApi;
import 'marketing_consent_test.dart' show FakeConsentApi;
import 'security_test.dart' show FakeSecurityApi;
import 'support.dart';
import 'support/fake_account.dart';
import 'support/shot.dart';

/// Opt-in captures of the V3.1 profile group on the 390x844 canvas of the Figma frames.
class _Backend extends FakeBackend implements AccountApi {
  _Backend(this.account);
  final FakeAccount account;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  Future<ProfileDetails> profileDetails() => account.profileDetails();
  @override
  Future<DeletionStatus> deletionStatus() => account.deletionStatus();
  @override
  Future<void> uploadAvatar(Uint8List bytes, String contentType, PhotoUploader uploader) async {}
}

class _Name implements ProfileApi {
  @override
  Future<ProfileName> getName() async => (displayName: 'Алия', surname: 'Нурланова');
  @override
  Future<ProfileName> putName(String displayName, String? surname) async => (displayName: displayName, surname: surname);
}

class _Payments implements PaymentsApi {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  PaymentIntent _p(String n, int sum, String day) => PaymentIntent(id: n, orderId: n, orderNumber: n, status: 'succeeded', amountTenge: sum, refundedTenge: 0, provider: 'mock', currency: 'KZT', createdAt: '2026-11-${day}T10:00:00+05:00', mode: 'online');
  @override
  Future<List<PaymentIntent>> payments() async => [_p('Z-100187', 4500, '12'), _p('Z-100160', 18000, '03')];
  @override
  Future<List<PaymentMethod>> methods() async => [PaymentMethod(id: 'm1', provider: 'mock', brand: 'Kaspi.kz', last4: '4587', isDefault: true), PaymentMethod(id: 'm2', provider: 'mock', brand: 'Halyk Bank', last4: '1123', isDefault: false)];
}

void main() {
  const size = Size(390, 844);

  testWidgets('captures: profile group', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final profile = UserProfile(remote: _Name(), account: FakeAccount());
    await signedIn(t, _Backend(FakeAccount()), size: size, openServices: false, profile: profile, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    final nav = Navigator.of(t.element(find.byKey(const Key('profile-list'))));

    Future<void> shot(Widget Function(BuildContext) page, String name) async {
      nav.push(MaterialPageRoute<void>(builder: page));
      await pause(t);
      await shotOf(t, key, name);
      nav.pop();
      await pause(t);
    }

    final favorites = FakeFavoritesApi([
      CatalogService(id: 'a', title: 'Замена смесителя', description: '', priceFromTenge: 8000, rating: 4.8, reviewCount: 12, favorite: true),
      CatalogService(id: 'b', title: 'Генеральная уборка', description: '', priceFromTenge: 15000, rating: null, reviewCount: 0, favorite: true),
    ]);
    final security = FakeSecurityApi()
      ..credentialList = const [SecurityCredential(id: 'p', type: 'password'), SecurityCredential(id: 'k', type: 'webauthn-passwordless', label: 'iPhone')]
      ..sessionList = [
        SecuritySession(id: 's1', clients: const ['zangar-client-android'], current: true, lastAccessAt: DateTime(2026, 12, 30, 10)),
        SecuritySession(id: 's2', clients: const ['zangar-web'], current: false, lastAccessAt: DateTime(2026, 12, 28, 9)),
      ];
    final ctx = t.element(find.byKey(const Key('profile-list')));
    final settings = ShellScope.of(ctx).settings;
    final controller = t.widget<ZangarApp>(find.byType(ZangarApp)).controller;

    await shot((_) => EditProfileScreen(profile: profile), 'edit-profile');
    nav.push(MaterialPageRoute<void>(builder: (_) => EditProfileScreen(profile: profile)));
    await pause(t);
    await t.tap(find.byKey(const Key('edit-profile-change-photo')));
    await pause(t);
    await t.tap(find.byKey(const Key('avatar-gallery')));
    await pause(t);
    await shotOf(t, key, 'edit-profile-photo-updated');
    nav.pop();
    await pause(t);
    await shot((_) => FavoritesScreen(api: favorites), 'favorites');
    await shot((_) => const LanguageSettingsScreen(), 'language');
    await shot((_) => const ThemeSettingsScreen(), 'theme');
    await shot((_) => const NotificationSettingsScreen(), 'notification-settings');
    await shot((_) => MarketingConsentScreen(api: FakeConsentApi()), 'marketing');
    await shot((_) => MarketingConsentScreen(api: FakeConsentApi(const MarketingConsent(push: true, sms: false, email: false, quietStartMinute: 22 * 60, quietEndMinute: 9 * 60, maxPerWeek: 2))), 'marketing-on');
    await shot((_) => const PrivacyScreen(), 'privacy');
    await shot((_) => const LegalScreen(doc: LegalDoc.privacy), 'legal');
    await shot((_) => DeleteAccountScreen(api: FakeAccount()), 'delete-account');
    await shot((_) => SecurityScreen(api: security), 'security');
    await shot((_) => PaymentHistoryScreen(api: _Payments()), 'payment-history');
    await shot((_) => PaymentMethodsScreen(api: _Payments()), 'payment-methods');
    nav.push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(controller: controller)));
    await pause(t);
    await t.ensureVisible(find.byKey(const Key('settings-logout')));
    await t.tap(find.byKey(const Key('settings-logout')));
    await pause(t);
    await shotOf(t, key, 'logout');
    expect(settings, isNotNull);
  });

  testWidgets('captures: guest profile', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final h = Harness();
    final backend = FakeBackend();
    await t.pumpWidget(RepaintBoundary(key: key, child: ZangarApp(verticals: VerticalRegistry(const []), controller: h.controller, catalog: backend, api: backend)));
    await h.controller.bootstrap();
    await pause(t);
    phoneChrome(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await shotOf(t, key, 'guest');
  });
}
