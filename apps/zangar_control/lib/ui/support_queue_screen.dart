import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import 'strings.dart';

String categoryLabel(Strings s, String c) => switch (c) {
      'order' => s['catOrder'],
      'payment' => s['catPayment'],
      'app' => s['catApp'],
      _ => s['catOther'],
    };

/// Open customer questions, read from the server. Answering sends the reply to the customer and removes the request from the queue.
class SupportQueueScreen extends StatefulWidget {
  const SupportQueueScreen({super.key, required this.api});
  final SupportApi api;

  @override
  State<SupportQueueScreen> createState() => _SupportQueueScreenState();
}

class _SupportQueueScreenState extends State<SupportQueueScreen> {
  List<SupportRequest>? _items;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.open();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _open(SupportRequest r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SupportReplyScreen(request: r, api: widget.api)));
    if (mounted) _load(); // the list always reflects the server
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['supportQueue']), actions: [IconButton(key: const Key('support-refresh'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))]),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _items == null) {
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
      ]);
    }
    final e = _error;
    if (e != null && _items == null) {
      if (e is ControlApiException && e.forbidden) {
        return ZStateView(key: const Key('support-forbidden'), icon: Icons.lock_outline, title: s['forbiddenTitle'], message: s['forbiddenBody']);
      }
      return ZErrorState(key: const Key('support-error'), title: s['supportLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final items = _items!;
    if (items.isEmpty) {
      return ZEmptyState(key: const Key('support-empty'), title: s['supportEmptyTitle'], message: s['supportEmptyBody'], actionLabel: s['refresh'], onAction: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          final r = items[i];
          return ZCard(
            key: Key('support-${r.id}'),
            onTap: () => _open(r),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(categoryLabel(s, r.category), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: ZSpace.xs),
              Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: ZSpace.xs),
              Text('${s['opened']}: ${formatWhen(s.lang, r.createdAt)}', style: TextStyle(color: ZangarColors.of(context).muted)),
            ]),
          );
        },
      ),
    );
  }
}

/// One question and the operator's answer. One tap sends one answer (single-flight); 409 means someone answered first.
class SupportReplyScreen extends StatefulWidget {
  const SupportReplyScreen({super.key, required this.request, required this.api});
  final SupportRequest request;
  final SupportApi api;

  @override
  State<SupportReplyScreen> createState() => _SupportReplyScreenState();
}

class _SupportReplyScreenState extends State<SupportReplyScreen> {
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    if (_text.text.trim().isEmpty) {
      setState(() => _error = s['replyRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.reply(widget.request.id, _text.text);
      if (mounted) nav.pop();
    } on ControlApiException catch (e) {
      if (!mounted) return;
      if (e.alreadyDecided || e.notFound) {
        nav.pop(); // the list reloads from the server and shows the truth
        return;
      }
      setState(() {
        _sending = false;
        _error = s['replyFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['replyFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final r = widget.request;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg), children: [
        Text(categoryLabel(s, r.category), key: const Key('support-category'), style: t.headlineMedium),
        const SizedBox(height: ZSpace.sm),
        Text('${s['opened']}: ${formatWhen(s.lang, r.createdAt)}', style: t.bodyMedium?.copyWith(color: z.muted)),
        if (r.bookingId != null) Text('${s['order']}: ${r.bookingId}', style: t.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        ZCard(child: Text(r.message, key: const Key('support-message'), style: t.bodyLarge)),
        const SizedBox(height: ZSpace.lg),
        TextField(key: const Key('support-reply'), controller: _text, maxLength: 1000, maxLines: 4, decoration: InputDecoration(labelText: s['replyLabel'])),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('reply-error'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('send-reply'), onPressed: _sending ? null : _send, child: Text(s['sendReply']))),
      ),
    );
  }
}
