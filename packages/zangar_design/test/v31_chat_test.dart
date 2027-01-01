import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('thread, composer and section header at 200 % text, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final text = TextEditingController();
      addTearDown(text.dispose);
      var sent = 0, all = 0;
      Widget app({required bool sending}) => MaterialApp(
        theme: zangarV31Theme(ZV31Family.client, brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Column(
            children: [
              ZV31SectionHeader(title: 'Сообщения', action: 'Все', onAction: () => all++),
              Expanded(
                child: ListView(
                  children: const [
                    ZV31ChatBubble(text: 'Буду через 15 минут', meta: '14:05', own: false, author: 'Мастер'),
                    ZV31ChatBubble(text: 'Жду', meta: '14:06', own: true),
                    ZV31ChatBubble(text: 'Хорошо', meta: '14:07', own: true, style: ZV31BubbleStyle.soft),
                    ZV31ChatBubble(text: 'Еду', meta: '14:08', own: false, style: ZV31BubbleStyle.soft),
                  ],
                ),
              ),
              ZV31Composer(
                controller: text,
                hint: 'Сообщение',
                sendLabel: 'Отправить',
                sendKey: const Key('send'),
                sending: sending,
                soft: brightness == Brightness.dark,
                onSend: () => sent++,
              ),
            ],
          ),
        ),
      );

      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(app(sending: false));
      expect(find.bySemanticsLabel(RegExp('Мастер, 14:05, Буду')), findsOneWidget);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.text('Все'));
      await tester.tap(find.byKey(const Key('send')));
      expect((all, sent), (1, 1));
      await tester.pumpWidget(app(sending: true));
      await tester.tap(find.byKey(const Key('send')));
      expect(sent, 1);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
