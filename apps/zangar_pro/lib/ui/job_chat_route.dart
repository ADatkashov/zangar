import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_chat.dart';
import 'job_screen.dart';

/// A tapped push of a new message: the job's chat, with the job behind it so Back leads there. Without network the
/// chat opens alone and shows what is saved.
Future<void> openJobChatFromPush(
  NavigatorState nav, {
  required ChatServices chat,
  required JobsApi api,
  required String jobId,
  required bool Function() signedIn,
}) async {
  Route<dynamic>? top;
  nav.popUntil((r) {
    top = r;
    return true;
  });
  if (top?.settings.name == ChatServices.routeName(jobId)) {
    chat.poke();
    return;
  }
  Job? job;
  try {
    job = (await api.list().timeout(const Duration(seconds: 8))).where((j) => j.id == jobId).firstOrNull;
  } on Object {
    // The chat itself says what it can.
  }
  if (!nav.mounted || !signedIn()) return;
  if (job != null) {
    nav.push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: 'push:job:$jobId'),
        builder: (_) => JobScreen(job: job!, api: api),
      ),
    );
  }
  nav.push(ChatScreen.route(services: chat, bookingId: jobId, loadHeader: jobChatHeaderLoader(api, jobId)));
}
