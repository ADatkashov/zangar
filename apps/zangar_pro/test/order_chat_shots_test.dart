// Opt-in captures of the order chat (see support/shot.dart); skipped in the normal run.
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/app.dart' show proDarkTheme, proLightTheme;

import '../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'support/fake_jobs.dart' show FakeApi, job;
import 'support/shot.dart';

FakeChatApi _conversation() {
  final now = CityTime.now();
  DateTime at(int days, int hour, int minute) => DateTime(now.year, now.month, now.day - days, hour, minute);
  const client = ChatAuthor.consumer;
  const me = ChatAuthor.specialist;
  return FakeChatApi(side: ChatSide.specialist)
    ..add('Здравствуйте! Заказ принял, буду завтра к 14:00.', author: me, at: at(1, 18, 2))
    ..add('Здравствуйте, отлично. Жду вас', author: client, at: at(1, 18, 5))
    ..add('Уже выезжаю', author: me, at: at(0, 13, 31))
    ..add('Подъезд 2', author: client, at: at(0, 13, 33))
    ..add('Позвоните в домофон, квартира на третьем этаже', author: client, at: at(0, 13, 34))
    ..add('Хорошо, буду через 15 минут', author: me, at: at(0, 13, 40))
    ..deliveredUpTo = 6
    ..readUpTo = 3;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('order chat captures ${brightness.name}', (t) async {
      await loadShotFonts();
      final dark = brightness == Brightness.dark ? '_dark' : '';
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(800, 1600);
      addTearDown(t.view.reset);
      final chatApi = _conversation();
      final chat = ChatServices(
        api: chatApi,
        cache: ChatCache(store: ChatStore.memory(), account: () => 'spec-1'),
      );
      final jobs = FakeApi([job(JobStatus.enRoute, id: 'o1', customerName: 'Айгерим Нурланова', orderNumber: 'ZG-1024')]);
      final shot = GlobalKey();
      Future<void> capture(String name) => t.runAsync(() async {
        final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = (await image.toByteData(format: ImageByteFormat.png))!;
        final dir = Platform.environment['ZANGAR_SHOTS']!;
        Directory(dir).createSync(recursive: true);
        File('$dir/$name$dark.png').writeAsBytesSync(bytes.buffer.asUint8List());
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: proLightTheme(),
            darkTheme: proDarkTheme(),
            themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => ChatScope(services: chat, child: child!),
            home: JobScreen(job: jobs.jobs.single, api: jobs),
          ),
        ),
      );
      await t.pumpAndSettle();
      // The job list is lazy: the entry is built only once it is scrolled near.
      Future<void> showEntry() => t.scrollUntilVisible(find.byKey(const Key('chat-entry')), 200, scrollable: find.byType(Scrollable).first);
      await showEntry();
      await t.pumpAndSettle();
      await capture('pro_job_entry');
      await t.tap(find.byKey(const Key('chat-entry')));
      await t.pumpAndSettle();
      await capture('pro_chat_active');
      await t.tap(find.byKey(const Key('chat-back')));
      await t.pumpAndSettle();
      jobs.jobs = [job(JobStatus.completed, id: 'o1', customerName: 'Айгерим Нурланова', orderNumber: 'ZG-1024')];
      chatApi
        ..canPost = false
        ..closedReason = ChatClosedReason.completed
        ..readUpTo = 6;
      await showEntry();
      await t.tap(find.byKey(const Key('chat-entry')));
      await t.pumpAndSettle();
      await capture('pro_chat_closed');
    }, skip: !shotsEnabled);
  }
}
