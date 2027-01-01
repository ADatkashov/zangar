import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/models.dart';
import 'ids.dart';
import 'load_error_state.dart';
import 'pro_comms_page.dart';
import 'strings.dart';
import 'thread_bubbles.dart';

typedef ThreadLoader = Future<List<ThreadMsg>> Function();
typedef ThreadPoster = Future<void> Function(String messageId, String body);

/// How a thread is drawn: chat bubbles (support requests), or the dated entries of the V3.1 dispute with its «Ответ»
/// field and pinned «Отправить».
enum ThreadStyle { bubbles, entries }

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

/// A dispute/support message thread: server messages oldest first, one composer with a
/// client-generated id (a retry replays the same message instead of duplicating it).
class ThreadView extends StatefulWidget {
  const ThreadView({
    super.key,
    required this.load,
    required this.post,
    this.readOnly = false,
    this.header,
    this.titleKey = 'thread',
    this.style = ThreadStyle.bubbles,
    this.footer,
  }) : assert(style == ThreadStyle.bubbles || header != null);
  final ThreadLoader load;
  final ThreadPoster post;
  final bool readOnly;
  final String titleKey;
  final ThreadStyle style;

  /// Under the messages, in the entries style.
  final Widget? footer;

  /// When set, the view fills its parent (ref 79): [header] and the messages scroll
  /// and the composer stays pinned to the bottom edge.
  final Widget? header;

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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['requestFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: const {RealtimeTopics.chat}, onRefresh: _refresh, child: _thread(context));

  Widget _thread(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final header = widget.header;
    final entries = widget.style == ThreadStyle.entries;
    Widget wrap(Widget body) => header == null
        ? body
        : ListView(
            padding: entries ? const EdgeInsets.fromLTRB(20, 8, 20, 24) : const EdgeInsets.all(ZSpace.md),
            children: [
              header,
              const SizedBox(height: ZSpace.md),
              body,
            ],
          );
    if (_loading && _messages == null) {
      return wrap(
        const Padding(
          padding: EdgeInsets.all(ZSpace.md),
          child: ZSkeleton(height: 72),
        ),
      );
    }
    if (_error != null && _messages == null) {
      return wrap(
        ProLoadErrorState(error: _error!, onRetry: _load),
      );
    }
    final messages = _messages ?? const <ThreadMsg>[];
    if (entries) return _entries(s, messages, wrap);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s[widget.titleKey], style: t.titleSmall),
        const SizedBox(height: ZSpace.sm),
        if (messages.isEmpty)
          Text(s['threadEmpty'], style: t.bodyMedium?.copyWith(color: z.muted))
        else
          ThreadBubbles(messages: messages),
      ],
    );
    if (header != null) {
      return Column(
        children: [
          Expanded(child: wrap(list)),
          if (!widget.readOnly)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZSpace.md,
                  ZSpace.xs,
                  ZSpace.md,
                  ZSpace.sm,
                ),
                child: _composer(s),
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        list,
        if (!widget.readOnly) ...[
          const SizedBox(height: ZSpace.sm),
          _composer(s),
        ],
      ],
    );
  }

  Widget _entries(Strings s, List<ThreadMsg> messages, Widget Function(Widget) wrap) => Column(
    children: [
      Expanded(
        child: wrap(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in messages)
                ThreadEntry(
                  key: Key('thread-msg-${m.id}'),
                  title: '${_author(s, m.authorRole)} · ${formatDay(s.lang, m.createdAt)}',
                  body: m.body,
                ),
              ?widget.footer,
              if (!widget.readOnly) ...[
                const SizedBox(height: 4),
                ProLabeled(label: s['reply'], child: _input(minLines: 1, maxLines: 4)),
              ],
            ],
          ),
        ),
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

  static String _author(Strings s, String role) => switch (role) {
    'pro' => s['you'],
    'control' => s['supportName'],
    _ => s['customer'],
  };

  Widget _input({String? hint, int? minLines, int maxLines = 1}) => TextField(
    key: const Key('thread-input'),
    controller: _controller,
    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
    minLines: minLines,
    maxLines: maxLines,
    decoration: InputDecoration(hintText: hint),
    onSubmitted: (_) => _send(),
  );

  Widget _composer(Strings s) => Row(
    children: [
      Expanded(child: _input(hint: s['writeMessage'])),
      const SizedBox(width: ZSpace.sm),
      IconButton.filled(
        key: const Key('thread-send'),
        // Design V2: a soft square tile next to the composer.
        style: IconButton.styleFrom(
          backgroundColor: ZangarColors.of(context).primaryContainer,
          foregroundColor: ZangarColors.of(context).primary,
          fixedSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        tooltip: s['threadSend'],
        onPressed: _sending ? null : _send,
        icon: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.send_rounded),
      ),
    ],
  );
}
