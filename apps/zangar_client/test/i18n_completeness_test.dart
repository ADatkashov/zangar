import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/account/strings_account.dart';
import 'package:zangar_client/beauty/strings_visit.dart';
import 'package:zangar_client/beauty/strings_beauty.dart';
import 'package:zangar_client/beauty/strings_promo.dart';
import 'package:zangar_client/checkout/strings_checkout.dart';
import 'package:zangar_client/disputes/strings_threads.dart';
import 'package:zangar_client/favorites/strings_favorites.dart';
import 'package:zangar_client/legal/strings_legal.dart';
import 'package:zangar_client/marketing/strings_marketing.dart';
import 'package:zangar_client/orders/strings_orders.dart';
import 'package:zangar_client/search/strings_search.dart';
import 'package:zangar_client/security/strings_security.dart';
import 'package:zangar_client/service_details/strings_details.dart';
import 'package:zangar_client/shell/strings_shell.dart';
import 'package:zangar_client/ui/strings_booking.dart';
import 'package:zangar_client/ui/strings_design.dart';
import 'package:zangar_client/verticals/strings_verticals.dart';

typedef Table = Map<String, Map<String, String>>;

/// Every translation table of the client. `lib/ui/strings.dart` keeps its table private, so it is read from source;
/// the public tables are imported AND parsed, which cross-checks the parser itself.
const _publicTables = <String, Table>{
  'lib/account/strings_account.dart': accountStrings,
  'lib/beauty/strings_beauty.dart': beautyStrings,
  'lib/beauty/strings_visit.dart': beautyVisitStrings,
  'lib/beauty/strings_promo.dart': beautyPromoStrings,
  'lib/checkout/strings_checkout.dart': checkoutStrings,
  'lib/disputes/strings_threads.dart': threadsStrings,
  'lib/favorites/strings_favorites.dart': favoritesStrings,
  'lib/legal/strings_legal.dart': legalStrings,
  'lib/marketing/strings_marketing.dart': marketingStrings,
  'lib/orders/strings_orders.dart': ordersStrings,
  'lib/search/strings_search.dart': searchStrings,
  'lib/security/strings_security.dart': securityStrings,
  'lib/service_details/strings_details.dart': detailsStrings,
  'lib/shell/strings_shell.dart': shellStrings,
  'lib/ui/strings_booking.dart': bookingStrings,
  'lib/ui/strings_design.dart': designStrings,
  'lib/verticals/strings_verticals.dart': verticalStrings,
};

const _langs = ['ru', 'kk', 'en'];

/// Keys whose value is legitimately the same in several languages (brands, units, symbols, proper names).
const _sameAllowed = <String>{
  'env',
  'langName',
  'secPasskey', // brand name
};

/// Kazakh values that are legitimately spelled like the Russian one: established loanwords and proper names.
const _kkSameAsRuAllowed = <String>{
  'Фото',
  'Смета',
  'Профиль',
  'Позиция',
  'Промокод',
  'Аккаунт',
  'Алматы',
  'Passkey (биометрия)',
  'Телефон (SMS-код)',
};

String _unescape(String s) => s
    .replaceAll(r'\n', '\n')
    .replaceAll(r"\'", "'")
    .replaceAll(r'\"', '"')
    .replaceAll(r'\$', r'$')
    .replaceAll(r'\\', r'\');

Table _parse(String path) {
  final src = File(path).readAsStringSync();
  final out = <String, Map<String, String>>{};
  final block = RegExp(r"^( *)'(ru|kk|en)': \{\n(.*?)^\1\},?$", multiLine: true, dotAll: true);
  final entry = RegExp(
    r"""^\s*'(\w+)':\s*(?:'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)")((?:\s*(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*"))*),""",
    multiLine: true,
  );
  final segment = RegExp(r"""'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)" """.trimRight());
  for (final b in block.allMatches(src)) {
    final m = out.putIfAbsent(b.group(2)!, () => <String, String>{});
    for (final e in entry.allMatches(b.group(3)!)) {
      final v = StringBuffer(_unescape(e.group(2) ?? e.group(3)!));
      for (final s in segment.allMatches(e.group(4) ?? '')) {
        v.write(_unescape(s.group(1) ?? s.group(2)!));
      }
      m[e.group(1)!] = v.toString();
    }
  }
  return out;
}

Map<String, Table> _allTables() {
  final root = Directory.current.path;
  final tables = <String, Table>{};
  // Public tables come from the imported objects (what the app really uses, including tables assembled from several files with
  // spreads, e.g. ordersStrings); only the private Strings._t table has to be parsed from source.
  tables.addAll(_publicTables);
  tables['lib/ui/strings.dart'] = _parse('$root/lib/ui/strings.dart');
  return tables;
}

Set<String> _placeholders(String v) => {
      ...RegExp(r'\{\w+\}').allMatches(v).map((m) => m.group(0)!),
      ...RegExp(r'%(?:\d+\$)?[sd]').allMatches(v).map((m) => m.group(0)!),
      ...RegExp(r'\$\{?\w+\}?').allMatches(v).map((m) => m.group(0)!),
    };

bool _hasWords(String v) {
  final stripped = v.replaceAll(RegExp(r'\{\w+\}|%[sd]'), '');
  return RegExp(r'[A-Za-zА-Яа-яӘәҒғҚқҢңӨөҰұҮүҺһІіЁё]{3,}').hasMatch(stripped);
}

void main() {
  final tables = _allTables();

  test('the private Strings table is parsed for all three languages', () {
    expect(tables['lib/ui/strings.dart']!.keys.toSet(), _langs.toSet());
  });

  test('every key exists in ru, kk and en', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      final all = {for (final l in _langs) ...?t[l]?.keys};
      for (final k in all) {
        for (final l in _langs) {
          if (!(t[l]?.containsKey(k) ?? false)) problems.add('$path: "$k" missing in $l');
        }
      }
    });
    expect(problems, isEmpty);
  });

  test('no key is defined in two tables (the first table silently shadows the second)', () {
    final seen = <String, String>{};
    final problems = <String>[];
    tables.forEach((path, t) {
      for (final k in t['ru']!.keys) {
        final prev = seen[k];
        if (prev != null) problems.add('"$k" defined in both $prev and $path');
        seen[k] = path;
      }
    });
    expect(problems, isEmpty);
  });

  test('no value is empty', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      for (final l in _langs) {
        t[l]!.forEach((k, v) {
          if (v.trim().isEmpty) problems.add('$path[$l][$k] is empty');
        });
      }
    });
    expect(problems, isEmpty);
  });

  test('placeholders match across languages', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      for (final k in t['ru']!.keys) {
        final ru = _placeholders(t['ru']![k]!);
        for (final l in ['kk', 'en']) {
          final v = t[l]![k];
          if (v == null) continue;
          if (!_setEq(ru, _placeholders(v))) problems.add('$path "$k": ru=$ru $l=${_placeholders(v)}');
        }
      }
    });
    expect(problems, isEmpty);
  });

  test('translatable values differ between ru, kk and en', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      for (final k in t['ru']!.keys) {
        if (_sameAllowed.contains(k)) continue;
        final ru = t['ru']![k]!, kk = t['kk']![k] ?? '', en = t['en']![k] ?? '';
        if (!_hasWords(ru)) continue;
        if (ru == en) problems.add('$path "$k": ru == en ("$ru")');
        if (kk == en && _hasWords(kk)) problems.add('$path "$k": kk == en ("$kk")');
      }
    });
    expect(problems, isEmpty);
  });

  test('Kazakh is not a copy of Russian and is written in Kazakh', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      for (final k in t['kk']!.keys) {
        if (_sameAllowed.contains(k)) continue;
        final kk = t['kk']![k]!, ru = t['ru']![k] ?? '';
        if (!_hasWords(kk)) continue;
        if (kk == ru && !_kkSameAsRuAllowed.contains(kk)) problems.add('$path "$k": kk == ru ("$kk")');
        // A sentence-like value must not be mostly Russian words (copy with a few words swapped).
        final kw = kk.toLowerCase().split(RegExp(r'[\s,.;:!?()]+')).where((w) => w.length > 2).toList();
        final rw = ru.toLowerCase().split(RegExp(r'[\s,.;:!?()]+')).where((w) => w.length > 2).toSet();
        if (kw.length >= 4 && kw.where(rw.contains).length * 2 > kw.length) problems.add('$path "$k": kk mostly Russian words ("$kk")');
      }
    });
    expect(problems, isEmpty);
  });

  test('no Cyrillic leaks into English values', () {
    final problems = <String>[];
    tables.forEach((path, t) {
      t['en']!.forEach((k, v) {
        if (RegExp(r'[А-Яа-яЁё]').hasMatch(v)) problems.add('$path[en][$k] has Cyrillic: "$v"');
      });
    });
    expect(problems, isEmpty);
  });
}

bool _setEq(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);
