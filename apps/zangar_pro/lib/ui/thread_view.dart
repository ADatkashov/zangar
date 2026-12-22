import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'ids.dart';
import 'strings.dart';

typedef ThreadLoader = Future<List<ThreadMsg>> Function();
typedef ThreadPoster = Future<void> Function(String messageId, String body);

/// A dispute/support message thread: server messages oldest first, one composer with a
/// client-generated id (a retry replays the same message instead of duplicating it).
class ThreadView extends StatefulWidget {
  const ThreadView({
    super.key,
    required this.load,
    required this.post,
    this.readOnly = false,
  });
  final ThreadLoader load;
  final ThreadPoster post;
  final bool readOnly;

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
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    final s = Strings.of(context);
    setState(() => _sending = true);
    try {
      await widget.post(newUuid(), body);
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

  String _authorLabel(Strings s, String role) => switch (role) {
    'pro' => s['you'],
    'control' => s['supportName'],
    _ => s['customer'],
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (_loading && _messages == null) {
      return const Padding(
        padding: EdgeInsets.all(ZSpace.md),
        child: ZSkeleton(height: 72),
      );
    }
    if (_error != null && _messages == null) {
      return ZErrorState(
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final messages = _messages ?? const <ThreadMsg>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['thread'], style: t.titleSmall),
        const SizedBox(height: ZSpace.sm),
        if (messages.isEmpty)
          Text(
            s['threadEmpty'],
            style: t.bodyMedium?.copyWith(color: z.muted),
          )
        else
          for (final m in messages)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('thread-msg-${m.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_authorLabel(s, m.authorRole)} · ${formatWhen(s.lang, m.createdAt)}',
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(m.body, style: t.bodyMedium),
                  ],
                ),
              ),
            ),
        if (!widget.readOnly) ...[
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('thread-input'),
                  controller: _controller,
                  decoration: InputDecoration(hintText: s['writeMessage']),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              IconButton.filled(
                key: const Key('thread-send'),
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
          ),
        ],
      ],
    );
  }
}
