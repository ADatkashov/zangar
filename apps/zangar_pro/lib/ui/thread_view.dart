import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/models.dart';
import 'ids.dart';
import 'load_error_state.dart';
import 'pro_comms_page.dart';
import 'strings.dart';

typedef ThreadLoader = Future<List<ThreadMsg>> Function();
typedef ThreadPoster = Future<void> Function(String messageId, String body);

/// One dated entry: who and when, then what was written.
class ThreadEntry extends StatelessWidget {
  const ThreadEntry({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            const SizedBox(height: 2),
            Text(body, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
  }
}

/// A dispute/support message thread (`V3`): the dated entries, the «Ответ» field and the pinned «Отправить». One
/// composer with a client-generated id (a retry replays the same message instead of duplicating it).
class ThreadView extends StatefulWidget {
  const ThreadView({
    super.key,
    required this.load,
    required this.post,
    this.readOnly = false,
    this.header,
    this.footer,
    this.withTime = false,
  });
  final ThreadLoader load;
  final ThreadPoster post;
  final bool readOnly;

  /// Above the messages (status, the first text).
  final Widget? header;

  /// Under the messages.
  final Widget? footer;

  /// The support frame dates its entries with the time, the dispute frame with the day.
  final bool withTime;

  @override
  State<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<ThreadView> {
  List<ThreadMsg>? _messages;
  Object? _error;
  bool _loading = true;
  bool _sending = false;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final m = await widget.load();
      if (!mounted) return;
      setState(() {
        _messages = m;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _messages);
      _error = e;
      setState(() => _loading = false);
    }
  }

  /// New messages from the other side appear without a skeleton; the composer's text is never touched.
  Future<void> _refresh() async {
    if (_loading || _sending) return;
    final m = await widget.load();
    if (!mounted || _loading || _sending) return;
    final shown = _messages;
    if (shown != null && shown.length == m.length && (m.isEmpty || shown.last.id == m.last.id)) return;
    setState(() {
      _messages = m;
      _error = null;
    });
  }

  String? _pendingId, _pendingBody;

  Future<void> _send() async {
    if (_sending) return;
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    final s = Strings.of(context);
    setState(() => _sending = true);
    try {
      // The same text keeps its id until the server answers, so a retry after a lost answer is not a second message.
      if (body != _pendingBody) {
        _pendingBody = body;
        _pendingId = newUuid();
      }
      await widget.post(_pendingId!, body);
      _pendingBody = null;
      _controller.clear();
      if (!mounted) return;
      setState(() => _sending = false);
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      // Above the pinned «Отправить», so a retry is not blocked by the message.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 88),
          content: Text(s['requestFailed']),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: const {RealtimeTopics.chat}, onRefresh: _refresh, child: _thread(context));

  Widget _thread(BuildContext context) {
    final s = Strings.of(context);
    Widget page(List<Widget> children) => ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [?widget.header, ...children],
    );
    if (_loading && _messages == null) {
      return page(const [Padding(padding: EdgeInsets.symmetric(vertical: ZSpace.md), child: ZSkeleton(height: 72))]);
    }
    if (_error != null && _messages == null) {
      // The full-page state needs a bounded height, so it does not go into the list.
      final failed = ProLoadErrorState(error: _error!, onRetry: _load);
      final header = widget.header;
      return header == null
          ? failed
          : Column(
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: header),
                Expanded(child: failed),
              ],
            );
    }
    return Column(
      children: [
        Expanded(
          child: page([
            for (final m in _messages ?? const <ThreadMsg>[])
              ThreadEntry(
                key: Key('thread-msg-${m.id}'),
                title:
                    '${_author(s, m.authorRole)} · '
                    '${widget.withTime ? formatWhen(s.lang, m.createdAt) : formatDay(s.lang, m.createdAt)}',
                body: m.body,
              ),
            ?widget.footer,
            if (!widget.readOnly) ...[
              const SizedBox(height: 4),
              ProLabeled(label: s['reply'], child: _input()),
            ],
          ]),
        ),
        if (!widget.readOnly)
          ProPinnedAction(
            child: FilledButton(
              key: const Key('thread-send'),
              onPressed: _sending ? null : _send,
              child: Text(_sending ? '…' : s['threadSend'], textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }

  static String _author(Strings s, String role) => switch (role) {
    'pro' => s['you'],
    'control' => s['supportName'],
    _ => s['customer'],
  };

  Widget _input() => TextField(
    key: const Key('thread-input'),
    controller: _controller,
    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
    minLines: 1,
    maxLines: 4,
    onSubmitted: (_) => _send(),
  );
}
