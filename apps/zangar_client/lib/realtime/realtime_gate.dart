import 'package:flutter/widgets.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../auth/auth_controller.dart';
import '../shell/notification_center.dart';

/// Ties the connection to the session: on only for a signed-in, unlocked account (never for a guest), dropped on
/// sign-out and on an account switch. Also keeps the app-wide notification feed (the unread badge) current.
class RealtimeGate extends StatelessWidget {
  const RealtimeGate({
    super.key,
    required this.client,
    required this.controller,
    required this.notifications,
    required this.child,
    this.lock,
  });

  final RealtimeClient? client;
  final AuthController controller;
  final NotificationCenter notifications;
  final AppLock? lock;
  final Widget child;

  String? _userId() {
    try {
      return controller.session.userId;
    } on FormatException {
      return null; // not a readable token: the sign-in state alone drives the connection
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = this.lock;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?lock]),
      child: RealtimeRefresh(
        topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.notification},
        onRefresh: () async {
          if (controller.phase == SignInPhase.signedIn) await notifications.load();
        },
        child: child,
      ),
      builder: (context, child) => RealtimeHost(
        client: client,
        signedIn: controller.phase == SignInPhase.signedIn && !(lock?.locked ?? false),
        userKey: _userId(),
        child: child!,
      ),
    );
  }
}
