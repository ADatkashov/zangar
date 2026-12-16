import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import 'access_denied_screen.dart';
import 'strings.dart';

String categoryLabel(Strings s, String c) => switch (c) {
  'order' => s['catOrder'],
  'payment' => s['catPayment'],
  'app' => s['catApp'],
  _ => s['catOther'],
};

(ZStatusKind, String) supportBadge(Strings s, SupportRequest r) =>
    r.status == 'answered'
    ? (ZStatusKind.confirmed, s['supStAnswered'])
    : (ZStatusKind.pending, s['supStOpen']);

IconData _categoryIcon(String c) => switch (c) {
  'payment' => Icons.payment_outlined,
  'order' => Icons.receipt_long_outlined,
  'app' => Icons.phone_android_outlined,
  _ => Icons.category_outlined,
};

/// Support queue (ref 177): status segments with counts, search, category filter,
/// desktop table and mobile cards over the fetched list (server cap applies).
class SupportQueueScreen extends StatefulWidget {
  const SupportQueueScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;
  final SupportApi api;

  @override
  State<SupportQueueScreen> createState() => _SupportQueueScreenState();
}

class _SupportQueueScreenState extends State<SupportQueueScreen> {
  static const _categories = ['order', 'payment', 'app', 'other'];

  List<SupportRequest>? _items;
  Object? _error;
  bool _loading = true;
  String _segment = 'all';
  String? _category;
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(SupportRequest r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportReplyScreen(request: r, api: widget.api),
      ),
    );
    if (mounted) _load(); // the list always reflects the server
  }

  bool _visible(SupportRequest r) {
    if (_segment == 'open' && r.status != 'open') return false;
    if (_segment == 'answered' && r.status != 'answered') return false;
    if (_category != null && r.category != _category) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${r.orderNumber} ${r.serviceTitle} ${r.partnerName} ${r.message}'
        .toLowerCase()
        .contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['supTitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s['supSubtitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('support-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _items == null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(key: const Key('support-forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
      }
      return ZErrorState(
        key: const Key('support-error'),
        title: s['supportLoadFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _items ?? const <SupportRequest>[];
    final visible = [
      for (final r in all)
        if (_visible(r)) r,
    ];
    int countOf(String status) => all.where((r) => r.status == status).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 50,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.md,
              vertical: ZSpace.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (id, labelKey, count) in <(String, String, int)>[
                  ('all', 'supSegAll', all.length),
                  ('open', 'supSegOpen', countOf('open')),
                  ('answered', 'supSegAnswered', countOf('answered')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key('sup-seg-$id'),
                      label: Text('${s[labelKey]} ($count)'),
                      selected: _segment == id,
                      onSelected: (_) => setState(() => _segment = id),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            0,
            ZSpace.md,
            ZSpace.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('support-search'),
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: s['supSearchHint'],
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                ),
              ),
              const SizedBox(height: ZSpace.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: const Key('sup-cat-all'),
                        label: Text(s['supThCategory']),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                    ),
                    for (final c in _categories)
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.xs),
                        child: ChoiceChip(
                          key: Key('sup-cat-$c'),
                          label: Text(categoryLabel(s, c)),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(
                  key: const Key('support-empty'),
                  title: s['supportEmptyTitle'],
                  message: s['supportEmptyBody'],
                  actionLabel: s['refresh'],
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide =
                          bounds.maxWidth >= 900 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide ? _table(s, visible) : _cards(s, visible);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _cards(Strings s, List<SupportRequest> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final r = items[i];
        final (kind, label) = supportBadge(s, r);
        return ZCard(
          key: Key('support-${r.id}'),
          onTap: () => _open(r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(categoryLabel(s, r.category), style: t.titleMedium),
                  ZStatusBadge(kind: kind, label: label),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: ZSpace.xs),
              Text(
                [
                  if (r.orderNumber.isNotEmpty) r.orderNumber,
                  formatWhen(s.lang, r.createdAt),
                ].join(' · '),
                style: TextStyle(color: z.muted),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<SupportRequest> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight, Color? color}) =>
        Expanded(
          flex: flex,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: weight,
              color: color,
            ),
          ),
        );
    return ListView(
      key: const Key('support-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['supThNumber'], 14),
              head(s['supThTopic'], 34),
              head(s['supThCategory'], 18),
              head(s['supThOrder'], 16),
              head(s['supThStatus'], 18),
              head(s['supThCreated'], 18),
              head(s['supThLastReply'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final r in items)
          InkWell(
            key: Key('support-${r.id}'),
            onTap: () => _open(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  cell(
                    r.id.length > 8 ? r.id.substring(0, 8) : r.id,
                    14,
                    color: colors.primary,
                    weight: FontWeight.w600,
                  ),
                  cell(r.message, 34),
                  Expanded(
                    flex: 18,
                    child: Row(
                      children: [
                        Icon(
                          _categoryIcon(r.category),
                          size: 16,
                          color: const Color(0xFF7939E4),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            categoryLabel(s, r.category),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(r.orderNumber.isEmpty ? '—' : r.orderNumber, 16),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: supportBadge(s, r).$1,
                        label: supportBadge(s, r).$2,
                      ),
                    ),
                  ),
                  cell(formatWhen(s.lang, r.createdAt), 18),
                  cell(
                    r.repliedAt == null
                        ? '—'
                        : formatWhen(s.lang, r.repliedAt!),
                    18,
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('support-shown'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// One support request thread (ref 030): facts, linked order, conversation bubbles with
/// evidence photos, and the operator reply composer while the request is open.
class SupportReplyScreen extends StatefulWidget {
  const SupportReplyScreen({
    super.key,
    required this.request,
    required this.api,
  });
  final SupportRequest request;
  final SupportApi api;

  @override
  State<SupportReplyScreen> createState() => _SupportReplyScreenState();
}

class _SupportReplyScreenState extends State<SupportReplyScreen> {
  final _text = TextEditingController();
  bool _sending = false;
  bool _answeredMine = false;
  String? _error;
  List<ThreadMessage>? _thread;
  bool _threadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadThread();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _loadThread() async {
    setState(() => _threadFailed = false);
    try {
      final thread = await widget.api.messages(widget.request.id);
      if (mounted) setState(() => _thread = thread);
    } catch (_) {
      if (mounted) setState(() => _threadFailed = true);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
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
      _text.clear();
      if (mounted) setState(() => _answeredMine = true);
      await _loadThread();
    } on ControlApiException catch (e) {
      if (!mounted) return;
      if (e.alreadyDecided || e.notFound) {
        await _loadThread();
        setState(() => _answeredMine = true);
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
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String get _shortId => widget.request.id.length > 8
      ? widget.request.id.substring(0, 8)
      : widget.request.id;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final r = widget.request;
    final (kind, badgeLabel) = supportBadge(s, r);
    final facts = ZCard(
      key: const Key('support-facts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['supTicket'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          _row(s['supThNumber'], _shortId),
          _row(s['supCreated'], formatWhen(s.lang, r.createdAt)),
          _row(s['supCategory'], categoryLabel(s, r.category)),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s['supStatus'],
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ),
                ZStatusBadge(kind: kind, label: badgeLabel),
              ],
            ),
          ),
        ],
      ),
    );
    final linked = ZCard(
      key: const Key('support-linked'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['supLinkedOrder'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          _row(
            s['supThOrder'],
            r.orderNumber.isEmpty ? (r.bookingId ?? '—') : r.orderNumber,
          ),
          if (r.serviceTitle.isNotEmpty) _row(s['supService'], r.serviceTitle),
        ],
      ),
    );
    final orderInfo =
        (r.orderNumber.isEmpty &&
            r.serviceTitle.isEmpty &&
            (r.specialistName ?? '').isEmpty)
        ? null
        : ZCard(
            key: const Key('support-order-info'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['supOrderInfo'], style: t.titleMedium),
                const SizedBox(height: ZSpace.sm),
                _row(s['supThOrder'], r.orderNumber),
                if (r.serviceTitle.isNotEmpty)
                  _row(s['supService'], r.serviceTitle),
                _row(s['supSpecialist'], r.specialistName ?? '—'),
                if (r.slot != null)
                  _row(s['odWhen'], formatWhen(s.lang, r.slot!)),
              ],
            ),
          );
    final threadCard = ZCard(
      key: const Key('support-thread'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${s['supThTopic']}: ${r.message}',
            style: t.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: ZSpace.md),
          _bubble(
            s,
            isClient: true,
            name: s['supClient'],
            time: r.createdAt,
            body: r.message,
            first: true,
          ),
          if (_threadFailed)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s['supThreadFailed'],
                      style: TextStyle(color: z.danger),
                    ),
                  ),
                  TextButton(onPressed: _loadThread, child: Text(s['retry'])),
                ],
              ),
            )
          else if (_thread == null)
            const Padding(
              padding: EdgeInsets.only(top: ZSpace.sm),
              child: ZSkeleton(height: 72),
            )
          else
            for (final m in _thread!)
              _bubble(
                s,
                isClient: m.authorRole != 'control',
                name: m.authorRole == 'control'
                    ? s['supSupport']
                    : s['supClient'],
                time: m.createdAt,
                body: m.body,
              ),
          const SizedBox(height: ZSpace.md),
          if (r.status == 'open' && !_answeredMine) ...[
            TextField(
              key: const Key('support-reply'),
              controller: _text,
              maxLength: 1000,
              maxLines: 4,
              decoration: InputDecoration(labelText: s['replyLabel']),
            ),
            if (_error != null) ...[
              const SizedBox(height: ZSpace.sm),
              Text(
                _error!,
                key: const Key('reply-error'),
                style: t.bodyMedium?.copyWith(
                  color: z.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: ZSpace.sm),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const Key('send-reply'),
                onPressed: _sending ? null : _send,
                child: Text(s['sendReply']),
              ),
            ),
          ] else if (_answeredMine && (r.reply ?? '').isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Text(
              r.reply!,
              key: const Key('support-reply-done'),
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          ],
        ],
      ),
    );
    final evidence = _evidenceCard(s);
    return Scaffold(
      appBar: AppBar(title: Text('#$_shortId')),
      body: ListView(
        key: const Key('support-detail'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Row(
            children: [
              ZStatusBadge(kind: kind, label: badgeLabel),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  [
                    if (r.orderNumber.isNotEmpty)
                      '${s['supThOrder']}: ${r.orderNumber}',
                    formatWhen(s.lang, r.createdAt),
                  ].join(' · '),
                  style: t.bodyMedium?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          LayoutBuilder(
            builder: (context, bounds) {
              if (bounds.maxWidth < 900) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    facts,
                    const SizedBox(height: ZSpace.md),
                    threadCard,
                    if (evidence != null) ...[
                      const SizedBox(height: ZSpace.md),
                      evidence,
                    ],
                    const SizedBox(height: ZSpace.md),
                    linked,
                    if (orderInfo != null) ...[
                      const SizedBox(height: ZSpace.md),
                      orderInfo,
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        facts,
                        const SizedBox(height: ZSpace.md),
                        linked,
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(child: threadCard),
                  const SizedBox(width: ZSpace.md),
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ?orderInfo,
                        if (evidence != null) ...[
                          if (orderInfo != null)
                            const SizedBox(height: ZSpace.md),
                          evidence,
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Flexible(
            child: Text(
              value,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(
    Strings s, {
    required bool isClient,
    required String name,
    required DateTime time,
    required String body,
    bool first = false,
  }) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: isClient
                ? const Color(0xFF7939E4).withValues(alpha: 0.14)
                : const Color(0xFF7939E4),
            child: Icon(
              isClient ? Icons.person_outline : Icons.support_agent_outlined,
              size: 18,
              color: isClient ? const Color(0xFF7939E4) : Colors.white,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: t.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      formatWhen(s.lang, time),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(ZSpace.sm),
                  decoration: BoxDecoration(
                    color: isClient
                        ? const Color(0xFF7939E4).withValues(alpha: 0.08)
                        : z.card,
                    border: Border.all(color: z.outline.withValues(alpha: 0.6)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    body,
                    key: first ? const Key('support-message') : null,
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _evidenceCard(Strings s) {
    final photos = <ThreadPhoto>[];
    final seen = <String>{};
    for (final m in _thread ?? const <ThreadMessage>[]) {
      for (final p in m.photos) {
        if (seen.add(p.id)) photos.add(p);
      }
    }
    if (photos.isEmpty) return null;
    return ZCard(
      key: const Key('support-evidence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s['supEvidence'],
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: ZSpace.sm),
          EvidencePhotos(
            load: () async => [
              for (final p in photos)
                EvidencePhoto(
                  id: p.id,
                  kindLabel: p.contentType.startsWith('image/')
                      ? s['photoEvidence']
                      : p.contentType,
                  sizeBytes: p.sizeBytes,
                ),
            ],
            viewUrl: (photoId) =>
                widget.api.photoViewUrl(widget.request.id, photoId),
            title: s['supEvidence'],
            emptyText: s['dspNoMessages'],
            errorText: s['dirFailed'],
            retryLabel: s['retry'],
            viewFailedText: s['photoViewFailed'],
            closeLabel: s['close'],
          ),
        ],
      ),
    );
  }
}
