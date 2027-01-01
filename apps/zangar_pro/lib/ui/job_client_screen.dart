import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_call_dialog.dart';
import 'job_chat.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'pro_comms_page.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Клиент»: the masked name, the note that calls and chat go through the platform, then the call (confirmed first,
/// `127:202880`) and the chat. The address row and the map buttons under them are not in the frame: they are the way
/// from here to the route.
class JobClientScreen extends StatefulWidget {
  const JobClientScreen({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<JobClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<JobClientScreen> {
  bool _busy = false;

  Future<void> _call() async {
    if (_busy || !await confirmClientCall(context) || !mounted) return;
    setState(() => _busy = true);
    final session = await widget.api.requestCall(widget.job.id).then<CallSession?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    setState(() => _busy = false);
    final s = Strings.of(context);
    // A real call needs no word from the app; the test mode and a failure do.
    final note = session == null ? s['callFailed'] : (session.mode == 'mock' ? s['callMockNote'] : null);
    if (note == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note, key: const Key('client-call-message'))));
  }

  void _openChat(ChatServices chat) => Navigator.of(context).push(
    ChatScreen.route(
      services: chat,
      bookingId: widget.job.id,
      header: jobChatHeader(Strings.of(context), widget.job),
      loadHeader: jobChatHeaderLoader(widget.api, widget.job.id),
    ),
  );

  void _openMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(job: widget.job, onDirections: () => openJobMap(context, widget.job)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final job = widget.job;
    final chat = ChatScope.maybeOf(context);
    return ProCommsPage(
      title: s['customer'],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          ProV31(
            child: ZV31ListRow(
              key: const Key('client-name'),
              icon: ZV31Glyph.user,
              title: job.customerName ?? s['customer'],
              subtitle: s['phoneHidden'],
            ),
          ),
          const SizedBox(height: 12),
          ProNotice(s['platformContact'], icon: Icons.verified_user_outlined),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('client-call'),
            onPressed: _busy ? null : _call,
            icon: const Icon(Icons.call_outlined, size: 20),
            label: Text(s['callAction']),
          ),
          if (chat != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('client-chat'),
              onPressed: () => _openChat(chat),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
              label: Text(s['writeAction']),
            ),
          ],
          const SizedBox(height: 12),
          ZV31ListRow(
            key: const Key('client-map'),
            icon: ZV31Glyph.mapPin,
            title: job.address,
            subtitle: s['onMap'],
            onTap: _openMap,
          ),
          const SizedBox(height: 8),
          JobMapButtons(job: job),
        ],
      ),
    );
  }
}
