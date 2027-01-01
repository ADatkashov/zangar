import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_status.dart';
import 'strings.dart';

/// The chat header of a job: only what the job returned.
ChatHeader jobChatHeader(Strings s, Job job) => ChatHeader(
  name: job.customerName ?? '',
  orderNumber: job.orderNumber ?? '',
  status: statusLabel(s, job.status),
);

Future<ChatHeader?> Function(BuildContext) jobChatHeaderLoader(JobsApi api, String jobId) => (context) async {
  final s = Strings.of(context);
  final job = (await api.list()).where((j) => j.id == jobId).firstOrNull;
  return job == null ? null : jobChatHeader(s, job);
};

/// The entry of the job screen; reachable after the job ends while there is something to read.
class JobChatEntry extends StatelessWidget {
  const JobChatEntry({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  Widget build(BuildContext context) => ChatEntry(
    bookingId: job.id,
    header: jobChatHeader(Strings.of(context), job),
    loadHeader: jobChatHeaderLoader(api, job.id),
    padding: const EdgeInsets.only(top: ZSpace.sm),
  );
}

/// The chat button of the job card (9625:87162): opens the chat and counts what is unread. [builder] gets a null
/// [open] where the app has no chat, so that no dead button is drawn.
class JobChatAction extends StatefulWidget {
  const JobChatAction({super.key, required this.api, required this.job, required this.builder});
  final JobsApi api;
  final Job job;
  final Widget Function(BuildContext context, VoidCallback? open, int unread) builder;

  @override
  State<JobChatAction> createState() => _JobChatActionState();
}

class _JobChatActionState extends State<JobChatAction> {
  ChatServices? _chat;
  int _unread = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chat = ChatScope.maybeOf(context);
    if (chat == _chat) return;
    _chat?.changes.removeListener(_load);
    _chat = chat?..changes.addListener(_load);
    unawaited(_load());
  }

  @override
  void dispose() {
    _chat?.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final chat = _chat;
    if (chat == null) return;
    try {
      final page = await chat.api.page(widget.job.id);
      if (mounted) setState(() => _unread = page.unread);
    } on Object {
      // The counter is informational; the chat itself says what went wrong.
    }
  }

  Future<void> _open(ChatServices chat) async {
    await Navigator.of(context).push(
      ChatScreen.route(
        services: chat,
        bookingId: widget.job.id,
        header: jobChatHeader(Strings.of(context), widget.job),
        loadHeader: jobChatHeaderLoader(widget.api, widget.job.id),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    return RealtimeRefresh(
      topics: const {RealtimeTopics.chat},
      bookingId: widget.job.id,
      onRefresh: _load,
      child: widget.builder(context, chat == null ? null : () => _open(chat), _unread),
    );
  }
}
