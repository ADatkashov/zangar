import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

const _modes = {
  'Client Light': (ZV31Family.client, Brightness.light),
  'Client Dark': (ZV31Family.client, Brightness.dark),
  'Work Light': (ZV31Family.work, Brightness.light),
  'Work Dark': (ZV31Family.work, Brightness.dark),
};

Map<String, Color> _colors(ZV31 z) => {
  'bg': z.bg,
  'surface': z.surface,
  'surfaceAlt': z.surfaceAlt,
  'ink': z.ink,
  'inkMuted': z.inkMuted,
  'primary': z.primary,
  'onPrimary': z.onPrimary,
  'primarySoft': z.primarySoft,
  'onPrimarySoft': z.onPrimarySoft,
  'accent': z.accent,
  'accentSoft': z.accentSoft,
  'onAccentSoft': z.onAccentSoft,
  'divider': z.divider,
  'controlBorder': z.controlBorder,
  'successFg': z.successFg,
  'successBg': z.successBg,
  'warningFg': z.warningFg,
  'warningBg': z.warningBg,
  'dangerFg': z.dangerFg,
  'dangerBg': z.dangerBg,
  'online': z.online,
  'inverse': z.inverse,
  'onInverse': z.onInverse,
  'onInverseMuted': z.onInverseMuted,
  'disabledBg': z.disabledBg,
  'disabledInk': z.disabledInk,
  'accentText': z.accentText,
};

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  final registry = jsonDecode(File('../../docs/design-system/registry/figma-v31.json').readAsStringSync()) as Map;
  Map values(String collection) =>
      (registry['variables'] as List).firstWhere((c) => (c as Map)['collection'] == collection)['values'] as Map;

  test('every colour and radius equals the Figma V3 variable of its mode', () {
    for (final MapEntry(key: mode, value: (family, brightness)) in _modes.entries) {
      final z = zangarV31Theme(family, brightness).extension<ZV31>()!;
      final colors = _colors(z);
      final expected = values('V3/Color');
      expect(colors.length, expected.length);
      for (final MapEntry(:key, :value) in expected.entries) {
        final hex = ((value as Map)[mode] as String).substring(1);
        expect(colors[(key as String).split('/').last], Color(int.parse('FF$hex', radix: 16)), reason: '$mode $key');
      }
    }
    for (final (mode, z) in [('Client', ZV31.clientLight), ('Work', ZV31.workLight)]) {
      final radii = {
        'tag': z.radiusTag, 'chip': z.radiusChip, 'thumb': z.radiusThumb, 'control': z.radiusControl, //
        'card': z.radiusCard, 'media': z.radiusMedia, 'sheet': z.radiusSheet, 'full': z.radiusFull,
      };
      final expected = values('V3/Shape');
      expect(radii.length, expected.length);
      for (final MapEntry(:key, :value) in expected.entries) {
        expect(radii[(key as String).split('/').last], ((value as Map)[mode] as num).toDouble(), reason: '$mode $key');
      }
    }
  });

  test('text pairs reach WCAG AA (4.5:1) in all four modes', () {
    for (final z in [ZV31.clientLight, ZV31.clientDark, ZV31.workLight, ZV31.workDark]) {
      final pairs = {
        'ink/bg': (z.ink, z.bg),
        'ink/surface': (z.ink, z.surface),
        'inkMuted/bg': (z.inkMuted, z.bg),
        'inkMuted/surface': (z.inkMuted, z.surface),
        'onPrimary/primary': (z.onPrimary, z.primary),
        'onPrimarySoft/primarySoft': (z.onPrimarySoft, z.primarySoft),
        'onAccentSoft/accentSoft': (z.onAccentSoft, z.accentSoft),
        'accentText/bg': (z.accentText, z.bg),
        'accentText/surface': (z.accentText, z.surface),
        'success': (z.successFg, z.successBg),
        'warning': (z.warningFg, z.warningBg),
        'danger': (z.dangerFg, z.dangerBg),
        'onInverse/inverse': (z.onInverse, z.inverse),
        'onInverseMuted/inverse': (z.onInverseMuted, z.inverse),
      };
      for (final MapEntry(:key, value: (fg, bg)) in pairs.entries) {
        expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: key);
      }
    }
  });

  test('the bundled Golos Text files load and are the family the styles name', () async {
    for (final weight in ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
      final data = await rootBundle.load('packages/zangar_design/fonts/GolosText_$weight.ttf');
      expect(data.lengthInBytes, greaterThan(60000));
    }
    expect(ZV31Text.body.fontFamily, 'packages/zangar_design/Golos Text');
  });

  testWidgets('a small phone at 200 % text shows themed controls without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (family, brightness) in _modes.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(family, brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            appBar: AppBar(title: const Text('Тапсырыс')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Мекенжай')),
                const Card(
                  child: Padding(padding: EdgeInsets.all(16), child: Text('12 000 ₸ · ұңғыма')),
                ),
                FilledButton(onPressed: () {}, child: const Text('Жалғастыру')),
                OutlinedButton(onPressed: () {}, child: const Text('Бас тарту')),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    }
  });
}
