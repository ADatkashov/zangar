import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/beauty/beauty_strings.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/notifications_screen.dart';
import 'package:zangar_business/ui/queue_screen.dart';
import 'package:zangar_business/ui/reviews_screen.dart';
import 'package:zangar_business/ui/schedule_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_business/ui/team_screen.dart';

import 'business_screens_test.dart' show job, pumpScreen;
import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart' show FakeServices;

/// RU/KK/EN completeness and dark / 320dp / 200% text audit
/// (docs/production/business/I18N_THEME_AUDIT.md).
void main() {
  test('every key exists in RU, KK and EN', () {
    final ru = Strings.tableKeys('ru');
    for (final lang in ['kk', 'en']) {
      final keys = Strings.tableKeys(lang);
      expect(ru.difference(keys), isEmpty, reason: 'keys missing in $lang');
      expect(keys.difference(ru), isEmpty, reason: 'keys in $lang with no RU source');
    }
  });

  test('every literal s[...] key used in lib/ is defined', () {
    final home = Strings.tableKeys('ru');
    final used = <String, String>{};
    final pattern = RegExp(r"\bs\[\s*'(\w+)'\s*\]");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in pattern.allMatches(f.readAsStringSync())) {
        // The Beauty workspace has its own table.
        used['${f.path.startsWith('lib/beauty/') ? 'beauty' : 'home'}:${m.group(1)}'] = f.path;
      }
    }
    final missing = used.entries
        .where((e) {
          final [table, key] = e.key.split(':');
          return !(table == 'beauty' ? BeautyStrings.table.keys.toSet() : home).contains(key);
        })
        .map((e) => '${e.key} (${e.value})')
        .toList();
    expect(missing, isEmpty);
  });

  test('English text has no Cyrillic, Kazakh weekday short names are Kazakh', () {
    final cyr = RegExp('[А-Яа-яӘәҒғҚқҢңӨөҰұҮүІі]');
    final bad = Strings.tableEntries('en').entries.where((e) => cyr.hasMatch(e.value)).map((e) => e.key).toList();
    expect(bad, isEmpty);
    expect(Strings('kk')['wd6'], 'Сн');
    expect(Strings('en')['companyStatusActive'], 'Active');
    expect(Strings('en')['mapTitle'], 'Map');
  });

  test('every Beauty string has all three languages and English has no Cyrillic', () {
    final cyrillic = RegExp('[А-Яа-яӘәҒғҚқҢңӨөҰұҮүІі]');
    for (final MapEntry(:key, value: texts) in BeautyStrings.table.entries) {
      expect(texts, hasLength(3), reason: key);
      expect(texts.every((t) => t.isNotEmpty), isTrue, reason: key);
      expect(cyrillic.hasMatch(texts[2]), isFalse, reason: key);
    }
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang, dark, 320dp at 200% text: no overflow on queue, services, team, schedule, reviews, notifications', (t) async {
      final orders = FakeApi([
        job(OrderStatus.pending, id: 'new', slot: DateTime(2026, 12, 8, 10), number: 'Z-100001', urgent: true),
        job(OrderStatus.confirmed, id: 'assigned', slot: DateTime(2026, 12, 8, 12), specialist: 'sp1'),
        job(OrderStatus.completed, id: 'done', slot: DateTime(2026, 12, 8, 13), specialist: 'sp1'),
      ]);
      const size = Size(320, 568);
      final screens = <Widget>[
        QueueScreen(api: orders),
        ServicesScreen(api: FakeServices()),
        TeamScreen(api: orders),
        ScheduleScreen(api: orders),
        ReviewsScreen(api: orders),
        NotificationsScreen(api: orders),
      ];
      for (final screen in screens) {
        await pumpScreen(t, screen, size: size, textScale: 2, lang: lang, brightness: Brightness.dark);
        expect(t.takeException(), isNull, reason: '${screen.runtimeType} $lang');
      }
    });
  }
}
