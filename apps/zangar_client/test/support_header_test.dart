import 'dart:io';
import 'dart:math' show max, min;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/account/account_widgets.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_client/shell/support_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, signedIn;
import 'support_test.dart' show FakeSupport;

void main() {
  // Real font metrics: the default test font is far wider than the app's, so it cannot judge line breaks.
  setUpAll(() async {
    for (final family in ['Inter', 'Manrope']) {
      final bytes = File('../../packages/zangar_design/fonts/$family-Variable.ttf').readAsBytesSync();
      await (FontLoader('packages/zangar_design/$family')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final golos = FontLoader('packages/zangar_design/Golos Text');
    for (final weight in ['400Regular', '600SemiBold', '700Bold']) {
      golos.addFont(Future.value(ByteData.sublistView(File('../../packages/zangar_design/fonts/GolosText_$weight.ttf').readAsBytesSync())));
    }
    await golos.load();
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('support screen titles are fully readable: $lang, 320 dp at 200% text', (t) async {
      final api = FakeSupport()
        ..stored.add(SupportRequest(id: '1a2b3c4d-0000', category: SupportCategory.app, message: 'Вопрос', answered: false, createdAt: DateTime(2026, 12, 7, 10)));
      await signedIn(t, FakeBackend(services: [electrician]), size: const Size(320, 640), textScale: 2, lang: lang, openServices: false, support: SupportCenter(remote: api));
      await t.tap(find.byKey(const Key('tab-profile')));
      await t.pumpAndSettle();
      Future<void> open(String key) async {
        // The list may still be scrolled after Back: start from the top (lazy rows above are not built).
        await t.drag(find.byType(Scrollable).last, const Offset(0, 3000));
        await t.pumpAndSettle();
        final target = find.byKey(Key(key));
        if (target.evaluate().isEmpty) await t.scrollUntilVisible(target, 100, scrollable: find.byType(Scrollable).last);
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
        await t.pumpAndSettle();
      }

      await open('menu-support');
      expectReadableTitle(t);
      for (final key in ['support-create', 'support-faq']) {
        await open(key);
        expectReadableTitle(t);
        await back();
      }
      await open('support-appeals');
      expectReadableTitle(t);
      await open('support-request-1a2b3c4d-0000');
      expectReadableTitle(t);
      expect(t.takeException(), isNull);
    });
  }
}

/// The whole title is laid out: nothing is cut off and no word is broken across lines.
void expectReadableTitle(WidgetTester t) {
  final keyed = find.byKey(const Key('support-title'));
  final title = find.descendant(of: keyed.evaluate().isEmpty ? find.byType(AccountHeader) : keyed, matching: find.byType(RichText)).evaluate().map((e) => e.renderObject! as RenderParagraph);
  // The bar holds the back glyph and the title; the title is the longest text.
  final paragraph = title.reduce((a, b) => a.text.toPlainText().length >= b.text.toPlainText().length ? a : b);
  final text = paragraph.text.toPlainText();
  expect(paragraph.didExceedMaxLines, isFalse, reason: text);
  expect(paragraph.maxLines, isNull, reason: text);
  for (final word in RegExp(r'\S+').allMatches(text)) {
    final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
    final tops = boxes.map((b) => b.top);
    // Boxes of one line differ by a few pixels between glyphs; a broken word differs by a whole line.
    expect(tops.reduce(max) - tops.reduce(min), lessThan(boxes.first.toRect().height / 2), reason: '"${word[0]}" is split in "$text"');
  }
}
