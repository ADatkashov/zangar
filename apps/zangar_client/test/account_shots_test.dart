import 'package:zangar_client/account/account_widgets.dart' show AccountHeader;
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/account/account_api.dart';
import 'package:zangar_client/shell/notification_center.dart';
import 'package:zangar_client/shell/user_profile.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'support/fake_account.dart';
import 'support/shot.dart';

/// Opt-in captures of profile and settings on the canvas of the 2026-12-24 references (852x1846 px).
class _Backend extends FakeBackend implements AccountApi {
  _Backend(this.account);
  final FakeAccount account;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  Future<ProfileDetails> profileDetails() => account.profileDetails();
  @override
  Future<List<MyReview>> myReviews() => account.myReviews();
  @override
  Future<DeletionStatus> deletionStatus() => account.deletionStatus();
  @override
  Future<DeletionStatus> requestDeletion() => account.requestDeletion();
  @override
  Future<void> cancelDeletion() => account.cancelDeletion();
}

class _Name implements ProfileApi {
  @override
  Future<ProfileName> getName() async => (displayName: 'Арсылан', surname: 'Датков');
  @override
  Future<ProfileName> putName(String displayName, String? surname) async => (displayName: displayName, surname: surname);
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final suffix = mode == ThemeMode.light ? '' : '-dark';
    testWidgets('captures: profile and settings$suffix', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      final key = GlobalKey();
      final account = FakeAccount()
        ..reviews = [MyReview(orderId: 'o1', orderNumber: 'Z-784390', serviceTitle: 'Установка смесителя', performerName: 'Алмат С.', rating: 5, comment: 'Всё сделано быстро и аккуратно.', createdAt: DateTime(2026, 12, 20), published: true)];
      final notifications = NotificationCenter();
      await signedIn(t, _Backend(account), size: const Size(426, 923), openServices: false, notifications: notifications,
          profile: UserProfile(remote: _Name(), account: account), wrap: (c) => RepaintBoundary(key: key, child: c));
      phoneChrome(t);
      t.platformDispatcher.platformBrightnessTestValue = mode == ThemeMode.dark ? Brightness.dark : Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await shotOf(t, key, 'profile$suffix');
      await t.tap(find.byKey(const Key('menu-reviews')));
      await pause(t);
      await shotOf(t, key, 'my-reviews$suffix');
      await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)));
      await pause(t);
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await shotOf(t, key, 'settings$suffix');
      for (final row in ['settings-notifications', 'settings-confidentiality']) {
        await t.tap(find.byKey(Key(row)));
        await pause(t);
        await shotOf(t, key, '$row$suffix');
        await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)));
        await pause(t);
      }
    });
  }
}
