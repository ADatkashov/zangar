import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/account/account_api.dart';
import 'package:zangar_client/account/profile_identity.dart';
import 'package:zangar_client/config.dart';
import 'package:zangar_client/shell/user_profile.dart';

import 'dart:io';

import 'support/fake_account.dart';

void main() {
  test('phone and short name are written as on the reference', () {
    expect(formatPhone('+77011234567'), '+7 701 123 45 67');
    expect(formatPhone('+15550001'), '+15550001');
    expect(ProfileIdentity.shortName('Арсылан', 'датков'), 'Арсылан Д.');
    expect(ProfileIdentity.shortName('Арсылан', null), 'Арсылан');
    expect(ProfileIdentity.shortName(null, null), isNull);
  });

  test('profile details follow the session and never fail the profile', () async {
    final account = FakeAccount();
    final profile = UserProfile(account: account);
    await profile.reloadDetails();
    expect(profile.phone, '+77011234567');
    account.failure = StateError('offline');
    await profile.reloadDetails();
    expect(profile.phone, '+77011234567');
    profile.clear();
    expect(profile.phone, isNull);
    expect(profile.avatarUrl, isNull);
  });

  test('the version shown in "About" is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.split(' ').last.split('+').first, AppConfig.version);
  });
}
