import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'fake_chat_api.dart';

export 'fake_chat_api.dart';

ChatServices services(FakeChatApi api, {Map<String, String>? values, String? Function()? account}) => ChatServices(
  api: api,
  cache: ChatCache(store: ChatStore.memory(values), account: account ?? () => 'user-1'),
);

class FakeSocket implements RealtimeSocket {
  void Function(String)? _message;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) =>
      _message = onMessage;

  @override
  void send(String destination, Map<String, String> headers) {}

  @override
  void close() {}

  void signal(String action, {String topic = 'chat', String booking = 'b1'}) =>
      _message!(jsonEncode({'topic': topic, 'action': action, 'bookingId': booking}));
}

(RealtimeClient, List<FakeSocket>) fakeRealtime() {
  final sockets = <FakeSocket>[];
  final client = RealtimeClient(
    RealtimeConfig.forService('https://api.test', replayPath: '/api/v1/realtime/events'),
    socket: () {
      final s = FakeSocket();
      sockets.add(s);
      return s;
    },
    pollInterval: Duration.zero,
  );
  return (client, sockets);
}

/// Lets futures finish and frames settle.
Future<void> settle(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.pumpAndSettle();
}

/// The theme of an app that opted into the soft look.
ThemeData softTheme(Brightness brightness) {
  final theme = zangarV31Theme(ZV31Family.client, brightness);
  final base = brightness == Brightness.light ? zangarLightTheme() : zangarDarkTheme();
  return theme.copyWith(extensions: [...base.extensions.values, ...theme.extensions.values, const ChatSoftLook()]);
}

Future<void> pumpApp(
  WidgetTester t,
  ChatServices chat,
  Widget home, {
  String lang = 'ru',
  Brightness brightness = Brightness.light,
  RealtimeClient? realtime,
  bool soft = false,
}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = const Size(800, 1600);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: soft ? softTheme(brightness) : (brightness == Brightness.light ? zangarLightTheme() : zangarDarkTheme()),
      builder: (context, child) => RealtimeHost(
        client: realtime,
        signedIn: true,
        child: ChatScope(services: chat, child: child!),
      ),
      home: home,
    ),
  );
  await settle(t);
}

Widget chatScreen(ChatServices chat) => ChatScreen(
  services: chat,
  bookingId: 'b1',
  header: const ChatHeader(name: 'Ерлан Сагынов', orderNumber: 'Z-1024', status: 'Мастер в пути'),
);
