import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'support_create_screen.dart';
import 'live_value.dart';
import 'load_error_state.dart';
import 'pro_comms_page.dart';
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
      showRefreshFailed(context, e, _requests);
      _error = e;
      setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    if (_loading) return;
    final r = await widget.api.supportRequests();
    if (mounted && !_loading) {
      setState(() {
        _requests = r;
        _error = null;
      });
    }
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreateRequestScreen(api: widget.api),
      ),
    );
    if (created == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.chat},
    onRefresh: _refresh,
    child: Builder(builder: _page),
  );

  /// `Pro / Profile / support requests` (frame 127:204021): one row per request and «Создать обращение» pinned below.
  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    return ProCommsPage(
      title: s['supportRequestsTitle'],
      bottom: FilledButton(
        key: const Key('support-new'),
        onPressed: _create,
        child: Text(s['newRequest'], textAlign: TextAlign.center),
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _requests == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 66),
            ),
        ],
      );
    }
    if (_error != null && _requests == null) {
      return ProLoadErrorState(
        key: const Key('support-error'),
        error: _error!,
        onRetry: _load,
      );
    }
    final requests = _requests ?? const <SupportReq>[];
    if (requests.isEmpty) {
      return ZEmptyState(
        key: const Key('support-empty'),
        title: s['noRequestsTitle'],
        // The create button is pinned below; no second one here.
        message: s['noRequestsBody'],
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          for (final r in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ZV31ListRow(
                key: Key('support-${r.id}'),
                icon: ZV31Glyph.inbox,
                title: _titleLine(r.message),
                subtitle: '${_status(s, r)} · ${formatDay(s.lang, r.createdAt)}',
                onTap: () => _open(r),
              ),
            ),
        ],
      ),
    );
  }

  static String _status(Strings s, SupportReq r) => s[r.isAnswered ? 'statusAnswered' : 'statusOpen'];

  /// The first line of the human message (there is no subject field), cut to keep the row short.
  String _titleLine(String m) {
    final line = _plainMessage(m).split('\n').first.trim().characters;
    return line.length > 70 ? '${line.take(70)}…' : line.toString();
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

  /// `Pro / Profile / support request detail` (frame 127:204038): status, what was written, the answers and the reply.
  Widget _header(Strings s, SupportReq r) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ZV31StatusTag(_status(s, r), tone: r.isAnswered ? ZV31Tone.success : ZV31Tone.warning),
      const SizedBox(height: 12),
      ThreadEntry(
        title: '${s['you']} · ${formatWhen(s.lang, r.createdAt)}',
        body: _plainMessage(r.message),
      ),
    ],
  );

  void _open(SupportReq r) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) {
          final s = Strings.of(context);
          return ProCommsPage(
            title: s['requestDetailsTitle'],
            body: LiveValue<SupportReq>(
              initial: r,
              topics: const {RealtimeTopics.chat},
              load: () async => (await widget.api.supportRequests()).where((x) => x.id == r.id).firstOrNull,
              builder: (_, current) {
                final reply = current.reply?.trim() ?? '';
                return ThreadView(
                  load: () => widget.api.supportMessages(r.id),
                  post: (id, body) async {
                    await widget.api.postSupportMessage(r.id, id, body);
                  },
                  withTime: true,
                  header: _header(s, current),
                  footer: reply.isEmpty ? null : ThreadEntry(title: s['supportReply'], body: reply),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
