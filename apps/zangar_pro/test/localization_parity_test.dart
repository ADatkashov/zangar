import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/beauty/strings.dart';
import 'package:zangar_pro/ui/plural.dart';
import 'package:zangar_pro/ui/strings.dart';

final _cyr = RegExp('[А-Яа-яЁё]');
final _kkOnly = RegExp('[ӘәҒғҚқҢңӨөҰұҮүҺһІі]');

void main() {
  final ru = Strings.table('ru');
  final kk = Strings.table('kk');
  final en = Strings.table('en');

  test('RU, KK and EN define exactly the same keys', () {
    final all = {...ru.keys, ...kk.keys, ...en.keys};
    final gaps = <String>[
      for (final k in all)
        if (!ru.containsKey(k) || !kk.containsKey(k) || !en.containsKey(k))
          '$k [ru:${ru.containsKey(k)} kk:${kk.containsKey(k)} en:${en.containsKey(k)}]',
    ];
    expect(gaps, isEmpty);
  });

  test('no empty values', () {
    for (final e in {'ru': ru, 'kk': kk, 'en': en}.entries) {
      final empty = [
        for (final p in e.value.entries)
          if (p.value.trim().isEmpty) p.key,
      ];
      expect(empty, isEmpty, reason: e.key);
    }
  });

  test('placeholders match across languages', () {
    final ph = RegExp(r'\{\w+\}');
    final bad = <String>[];
    for (final k in ru.keys) {
      Set<String> of(Map<String, String> m) =>
          ph.allMatches(m[k] ?? '').map((x) => x.group(0)!).toSet();
      if (of(ru).difference(of(kk)).isNotEmpty ||
          of(kk).difference(of(ru)).isNotEmpty ||
          of(ru).difference(of(en)).isNotEmpty ||
          of(en).difference(of(ru)).isNotEmpty) {
        bad.add(k);
      }
    }
    expect(bad, isEmpty);
  });

  test('English has no Cyrillic; Kazakh is not a Russian copy', () {
    expect([
      for (final p in en.entries)
        if (_cyr.hasMatch(p.value)) p.key,
    ], isEmpty);
    final copies = [
      for (final k in kk.keys)
        if (kk[k] == ru[k] &&
            _cyr.hasMatch(kk[k]!) &&
            !_kkOnly.hasMatch(kk[k]!))
          k,
    ];
    // Allowed: proper nouns, units and shared abbreviations.
    expect(copies.toSet().difference(_sharedCyrillic), isEmpty);
  });

  test('every literal s[\'key\'] used in lib/ exists in all languages', () {
    final use = RegExp(r"\bs\['(\w+)'\]");
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('/localization/')) continue;
      // The Beauty workspace has its own table.
      final table = f.path.startsWith('lib/beauty/') ? BeautyStrings.table['ru']! : ru;
      for (final m in use.allMatches(f.readAsStringSync())) {
        final k = m.group(1)!;
        if (!table.containsKey(k)) missing.add('$k (${f.path})');
      }
    }
    expect(missing, isEmpty);
  });

  test('Beauty: RU, KK and EN define the same non-empty keys with the same placeholders', () {
    final ph = RegExp(r'\{\w+\}');
    final tables = BeautyStrings.table;
    for (final lang in ['kk', 'en']) {
      expect(tables[lang]!.keys.toSet(), tables['ru']!.keys.toSet(), reason: lang);
    }
    for (final k in tables['ru']!.keys) {
      Set<String> of(String l) => ph.allMatches(tables[l]![k]!).map((m) => m.group(0)!).toSet();
      for (final l in ['ru', 'kk', 'en']) {
        expect(tables[l]![k]!.trim(), isNotEmpty, reason: '$l $k');
        expect(of(l), of('ru'), reason: '$l $k');
      }
    }
    expect([for (final p in tables['en']!.entries) if (_cyr.hasMatch(p.value)) p.key], isEmpty);
  });

  group('plural forms', () {
    test('ru one/few/many', () {
      expect(
        [
          1,
          2,
          4,
          5,
          11,
          12,
          14,
          21,
          22,
          25,
          101,
          111,
          0,
        ].map((n) => pluralForm('ru', n)).toList(),
        [
          'One',
          'Few',
          'Few',
          'Many',
          'Many',
          'Many',
          'Many',
          'One',
          'Few',
          'Many',
          'One',
          'Many',
          'Many',
        ],
      );
    });
    test('en and kk one/many', () {
      for (final l in ['en', 'kk']) {
        expect(pluralForm(l, 1), 'One');
        expect(pluralForm(l, 2), 'Many');
        expect(pluralForm(l, 0), 'Many');
      }
    });
    test('count phrases', () {
      expect(Strings('ru').plural('ordersCount', 1), '1 заказ');
      expect(Strings('ru').plural('ordersCount', 3), '3 заказа');
      expect(Strings('ru').plural('ordersCount', 12), '12 заказов');
      expect(Strings('ru').plural('ordersCount', 21), '21 заказ');
      expect(Strings('en').plural('ordersCount', 1), '1 job');
      expect(Strings('en').plural('ordersCount', 2), '2 jobs');
      expect(Strings('kk').plural('ordersCount', 5), '5 тапсырыс');
      expect(Strings('en').plural('photoCount', 1), '1 photo');
      expect(Strings('en').plural('photoCount', 3), '3 photos');
      expect(Strings('ru').plural('reviewsLower', 2), 'отзыва');
      expect(Strings('ru').plural('reviewsLower', 5), 'отзывов');
      expect(Strings('ru').plural('reviewsLower', 1), 'отзыв');
      expect(Strings('en').plural('todayJobs', 1), 'Today: 1 job');
      expect(Strings('ru').plural('todayJobs', 22), 'Сегодня: 22 заказа');
    });
    test('every plural family has One and Many in all languages', () {
      final bases = {
        for (final k in ru.keys)
          if (k.endsWith('Many')) k.substring(0, k.length - 4),
      };
      for (final b in bases) {
        for (final m in [ru, kk, en]) {
          expect(m.containsKey('${b}One'), isTrue, reason: b);
        }
        expect(ru.containsKey('${b}Few'), isTrue, reason: b);
      }
    });
  });
}

// Keys whose Kazakh text intentionally equals the Russian one (abbreviations,
// units, shared proper nouns). Keep this list explicit and reviewed.
const _sharedCyrillic = <String>{
  // Loanwords/abbreviations spelled identically in Russian and Kazakh.
  'estimateNo', 'estimateTitle', 'unitMb', 'photoCamera', 'photoGallery',
  'lineMaterial', 'unit_m', 'ratingLabel', 'tabProfile', 'minutesUnit',
  'routeLabel', 'routeKm', 'routeMin', 'customer',
  'photoCountOne', 'photoCountFew', 'photoCountMany', // «{n} фото»
  'todayRoute', 'todayPhotos',
  'jobSlotLength', 'minutesShort', // «Слот», «мин»
};
