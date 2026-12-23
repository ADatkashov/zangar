import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'support_create_screen.dart';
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
  String _statusFilter = 'all';
  String _query = '';
  bool _searchOpen = false;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
        builder: (_) => CreateRequestScreen(api: widget.api),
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
      appBar: AppBar(
        title: Text(s['supportRequestsTitle']),
        actions: [
          IconButton(
            key: const Key('support-search-toggle'),
            tooltip: s['supportSearchTooltip'],
            icon: const Icon(Icons.search),
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) {
                _query = '';
                _search.clear();
              }
            }),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('support-new'),
            onPressed: _create,
            icon: const Icon(Icons.add, size: 20),
            label: Text(s['newRequest']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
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
    final visible = requests.where((r) {
      final statusOk = switch (_statusFilter) {
        'open' => r.status == 'open',
        'answered' => r.status == 'answered',
        _ => true,
      };
      final queryOk =
          _query.trim().isEmpty ||
          _plainMessage(r.message)
              .toLowerCase()
              .contains(_query.trim().toLowerCase());
      return statusOk && queryOk;
    }).toList();
    Widget chip(String value, String label, int count) {
      final selected = _statusFilter == value;
      return InkWell(
        key: Key('support-filter-$value'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _statusFilter = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? z.primary : z.skeleton,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : z.ink,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.25)
                      : z.card,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : z.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          if (_searchOpen) ...[
            TextField(
              key: const Key('support-search'),
              controller: _search,
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: s['searchHint'],
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip('all', s['supportFilterAll'], requests.length),
                const SizedBox(width: ZSpace.sm),
                chip(
                  'open',
                  s['supportFilterOpen'],
                  requests.where((r) => r.status == 'open').length,
                ),
                const SizedBox(width: ZSpace.sm),
                chip(
                  'answered',
                  s['supportFilterAnswered'],
                  requests.where((r) => r.status == 'answered').length,
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.lg),
              child: Text(
                s['noRequestsBody'],
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            ),
          for (final r in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('support-${r.id}'),
                onTap: () => _open(r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _catLabel(s, r.category),
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            formatWhen(s.lang, r.createdAt),
                            textAlign: TextAlign.end,
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _titleLine(r.message),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_previewLine(r.message).isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        _previewLine(r.message),
                        style: t.bodyMedium?.copyWith(color: z.muted),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: ZSpace.sm),
                    Row(
                      children: [
                        ZStatusBadge(
                          kind: r.status == 'answered'
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: r.status == 'answered'
                              ? s['statusAnswered']
                              : s['statusOpen'],
                        ),
                        const Spacer(),
                        Icon(Icons.chevron_right, color: z.muted, size: 22),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Ref 78 card title: the first line of the human message (there is no subject field).
  String _titleLine(String m) => _plainMessage(m).split('\n').first.trim();

  String _previewLine(String m) {
    final lines = _plainMessage(m).split('\n').skip(1).join(' ').trim();
    return lines;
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
