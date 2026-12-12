import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'ids.dart';
import 'strings.dart';
import 'thread_view.dart';

/// The specialist's support requests (refs 77–79): create by client-generated id, list, thread.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  List<SupportReq>? _requests;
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
      final r = await widget.api.supportRequests();
      if (!mounted) return;
      setState(() {
        _requests = r;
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

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _CreateRequestScreen(api: widget.api),
      ),
    );
    if (created == true && mounted) _load();
  }

  String _catLabel(Strings s, String c) => switch (c) {
    'order' => s['cat_order'],
    'payment' => s['cat_payment'],
    'app' => s['cat_app'],
    _ => s['cat_other'],
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['supportRequestsTitle'])),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('support-new'),
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(s['newRequest']),
      ),
      body: _body(s, t, z),
    );
  }

  Widget _body(Strings s, TextTheme t, ZangarColors z) {
    if (_loading && _requests == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 88),
            ),
        ],
      );
    }
    if (_error != null && _requests == null) {
      return ZErrorState(
        key: const Key('support-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final requests = _requests ?? const <SupportReq>[];
    if (requests.isEmpty) {
      return ZEmptyState(
        key: const Key('support-empty'),
        title: s['noRequestsTitle'],
        message: s['noRequestsBody'],
        actionLabel: s['newRequest'],
        onAction: _create,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (final r in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('support-${r.id}'),
                onTap: () => _open(r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(_catLabel(s, r.category), style: t.titleMedium),
                        ZStatusBadge(
                          kind: r.status == 'answered'
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: r.status == 'answered'
                              ? s['statusAnswered']
                              : s['statusOpen'],
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      _plainMessage(r.message),
                      style: t.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      formatWhen(s.lang, r.createdAt),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Server-recorded job reports carry a structured prefix; show the human remainder.
  String _plainMessage(String m) {
    if (m.startsWith('RESCHEDULE_REQUESTED ')) {
      return m.substring('RESCHEDULE_REQUESTED '.length);
    }
    if (m.startsWith('PROBLEM_REPORTED ')) {
      return m.substring('PROBLEM_REPORTED '.length);
    }
    return m;
  }

  void _open(SupportReq r) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['requestDetailsTitle'])),
          body: ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(_catLabel(s, r.category), style: t.titleMedium),
                        ZStatusBadge(
                          kind: r.status == 'answered'
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: r.status == 'answered'
                              ? s['statusAnswered']
                              : s['statusOpen'],
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(formatWhen(s.lang, r.createdAt), style: t.bodySmall),
                    const SizedBox(height: ZSpace.sm),
                    Text(_plainMessage(r.message), style: t.bodyLarge),
                    if (r.reply != null && r.reply!.trim().isNotEmpty) ...[
                      const Divider(height: ZSpace.lg),
                      Text(s['supportReply'], style: t.titleSmall),
                      Text(r.reply!, style: t.bodyMedium),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              ThreadView(
                load: () => widget.api.supportMessages(r.id),
                post: (id, body) async {
                  await widget.api.postSupportMessage(r.id, id, body);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateRequestScreen extends StatefulWidget {
  const _CreateRequestScreen({required this.api});
  final JobsApi api;

  @override
  State<_CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<_CreateRequestScreen> {
  String _category = 'order';
  final _message = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final message = _message.text.trim();
    if (message.length < 5) {
      setState(() => _error = s['messageTooShort']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.createSupport(
        newUuid(),
        category: _category,
        message: message,
      );
      if (mounted) Navigator.pop(context, true);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.supportLimit ? s['requestFailed'] : s['requestFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['requestFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['createRequestTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['category']),
          const SizedBox(height: ZSpace.xs),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'order',
                label: Text(
                  s['cat_order'],
                  key: const Key('support-cat-order'),
                ),
              ),
              ButtonSegment(
                value: 'app',
                label: Text(s['cat_app'], key: const Key('support-cat-app')),
              ),
              ButtonSegment(
                value: 'other',
                label: Text(
                  s['cat_other'],
                  key: const Key('support-cat-other'),
                ),
              ),
            ],
            selected: {_category},
            onSelectionChanged: (v) => setState(() => _category = v.first),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('support-message'),
            controller: _message,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: s['requestMessage'],
              errorText: _error,
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('support-send'),
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? '…' : s['sendRequest']),
          ),
        ],
      ),
    );
  }
}
