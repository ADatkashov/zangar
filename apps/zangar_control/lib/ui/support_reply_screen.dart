import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import 'dispute_v31.dart';
import 'localization/dispute_v31_loc.dart';
import 'support_triage.dart';
import 'strings.dart';

import 'support_labels.dart';
import '../realtime/live.dart';

/// One support request thread (ref 030): facts, linked order, conversation bubbles with
/// evidence photos, and the operator reply composer while the request is open.
class SupportReplyScreen extends StatefulWidget {
  const SupportReplyScreen({
    super.key,
    required this.request,
    required this.api,
    this.queueItem,
    this.sla,
    this.embedded = false,
    this.onAnswered,
    this.onChanged,
  });

  /// The thread and its context as two panes inside the queue (Figma 127:245945).
  final bool embedded;

  /// Embedded only: the reply went out, or the request was answered elsewhere.
  final VoidCallback? onAnswered;

  /// Priority or assignee changed.
  final ValueChanged<SupportQueueItem>? onChanged;

  /// SLA/assignment state when opened from the SLA queue (slot 075); null shows no triage card.
  final SupportQueueItem? queueItem;
  final SupportSlaApi? sla;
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

  /// [quiet] (a live signal): a failed read keeps what is shown.
  Future<void> _loadThread({bool quiet = false}) async {
    if (!quiet) setState(() => _threadFailed = false);
    try {
      final thread = await widget.api.messages(widget.request.id);
      if (mounted) {
        setState(() {
          _thread = thread;
          _threadFailed = false;
        });
      }
    } catch (_) {
      if (mounted && !quiet) setState(() => _threadFailed = true);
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
      if (mounted) widget.onAnswered?.call();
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

  String get _shortId => widget.request.id.length > 8 ? widget.request.id.substring(0, 8) : widget.request.id;

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.support, onRefresh: () => _loadThread(quiet: true), child: v31Scope(_screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final r = widget.request;
    final item = widget.queueItem;
    final slaApi = widget.sla;
    final (kind, badgeLabel) = supportBadge(s, r);
    final tag = item != null
        ? supportSlaTag(s, item, textKey: widget.embedded ? const Key('triage-sla') : null)
        : V31Tag(
            label: badgeLabel,
            icon: kind == ZStatusKind.pending ? Icons.schedule : Icons.check_circle_outline,
            tone: kind == ZStatusKind.pending ? V31Tone.warning : V31Tone.success,
          );
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              r.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZV31Text.title.copyWith(color: z.ink),
            ),
            tag,
          ],
        ),
        const SizedBox(height: 8),
        Text(
          [
            categoryLabel(s, r.category),
            if (r.orderNumber.isNotEmpty) '${s['supThOrder']} №${r.orderNumber}',
            if (r.serviceTitle.isNotEmpty) r.serviceTitle,
            '${s['supCreated']} ${formatWhen(s.lang, r.createdAt)}',
          ].join(' · '),
          style: ZV31Text.caption.copyWith(color: z.inkMuted),
        ),
      ],
    );
    final messages = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Message(
          key: const Key('support-message'),
          author: '${s['supClient']} · ${formatWhen(s.lang, r.createdAt)}',
          body: r.message,
        ),
        if (_threadFailed)
          Row(
            children: [
              Expanded(
                child: Text(s['supThreadFailed'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
              ),
              TextButton(onPressed: _loadThread, child: Text(s['retry'])),
            ],
          )
        else if (_thread == null)
          const Padding(padding: EdgeInsets.only(top: 8), child: ZSkeleton(height: 72))
        else
          for (final m in _thread!)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: V31Message(
                author:
                    '${m.authorRole == 'control' ? s['supSupport'] : s['supClient']} · ${formatWhen(s.lang, m.createdAt)}',
                body: m.body,
              ),
            ),
      ],
    );
    final composer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r.status == 'open' && !_answeredMine) ...[
          const Divider(height: 25),
          V31Field(
            label: dv(context, 'replyTo'),
            child: TextField(
              key: const Key('support-reply'),
              controller: _text,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(hintText: s['replyLabel'], counterText: ''),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const Key('reply-error'),
              style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('send-reply'),
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send_outlined, size: 20),
              label: Text(s['sendReply']),
            ),
          ),
        ] else if (_answeredMine && (r.reply ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            r.reply!,
            key: const Key('support-reply-done'),
            style: ZV31Text.body.copyWith(color: z.inkMuted),
          ),
        ],
      ],
    );
    final triage = item == null || slaApi == null
        ? null
        : SupportTriageCard(item: item, api: slaApi, showSla: !widget.embedded, onChanged: widget.onChanged);
    final evidence = _evidence(context, s);
    final order = _orderBlocks(context, s);
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (triage != null) ...[triage, const SizedBox(height: 16)],
        ...order,
        if (evidence != null) ...[const SizedBox(height: 16), evidence],
      ],
    );
    if (widget.embedded) {
      return Row(
        key: const Key('support-detail'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: V31Pane(
              key: const Key('support-thread'),
              child: LayoutBuilder(
                builder: (context, bounds) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    head,
                    const SizedBox(height: 12),
                    Expanded(child: SingleChildScrollView(child: messages)),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.5),
                      child: SingleChildScrollView(child: composer),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: v31ContextWidth,
            child: V31Pane(child: SingleChildScrollView(child: side)),
          ),
        ],
      );
    }
    final thread = V31Pane(
      key: const Key('support-thread'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [head, const SizedBox(height: 12), messages, composer],
      ),
    );
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: Text('#$_shortId')),
      body: ListView(
        key: const Key('support-detail'),
        padding: const EdgeInsets.all(16),
        children: [
          LayoutBuilder(
            builder: (context, bounds) => bounds.maxWidth < 900
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      thread,
                      const SizedBox(height: 16),
                      V31Pane(child: side),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: thread),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: v31ContextWidth,
                        child: V31Pane(child: side),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// What is known about the request and its order; the queue row carries only the order number.
  List<Widget> _orderBlocks(BuildContext context, Strings s) {
    final r = widget.request;
    final (_, badgeLabel) = supportBadge(s, r);
    final hasOrder = r.orderNumber.isNotEmpty || r.serviceTitle.isNotEmpty || (r.specialistName ?? '').isNotEmpty;
    if (widget.embedded) {
      // The head already carries category and dates; the column shows the order only.
      return [
        Column(
          key: const Key('support-order-info'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V31Heading(r.orderNumber.isEmpty ? dv(context, 'noOrder') : '${s['supThOrder']} №${r.orderNumber}'),
            if (r.serviceTitle.isNotEmpty) V31Line(s['supService'], r.serviceTitle),
            if ((r.specialistName ?? '').isNotEmpty) V31Line(s['supSpecialist'], r.specialistName!),
            if (r.slot != null) V31Line(s['odWhen'], formatWhen(s.lang, r.slot!)),
          ],
        ),
      ];
    }
    return [
      Column(
        key: const Key('support-facts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V31Heading(s['supTicket']),
          V31Line(s['supThNumber'], _shortId),
          V31Line(s['supCreated'], formatWhen(s.lang, r.createdAt)),
          V31Line(s['supCategory'], categoryLabel(s, r.category)),
          V31Line(s['supStatus'], badgeLabel),
        ],
      ),
      const SizedBox(height: 16),
      Column(
        key: const Key('support-linked'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V31Heading(s['supLinkedOrder']),
          V31Line(s['supThOrder'], r.orderNumber.isEmpty ? (r.bookingId ?? '—') : r.orderNumber),
          if (r.serviceTitle.isNotEmpty) V31Line(s['supService'], r.serviceTitle),
        ],
      ),
      if (hasOrder) ...[
        const SizedBox(height: 16),
        Column(
          key: const Key('support-order-info'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V31Heading(s['supOrderInfo']),
            V31Line(s['supThOrder'], r.orderNumber),
            if (r.serviceTitle.isNotEmpty) V31Line(s['supService'], r.serviceTitle),
            V31Line(s['supSpecialist'], r.specialistName ?? '—'),
            if (r.slot != null) V31Line(s['odWhen'], formatWhen(s.lang, r.slot!)),
          ],
        ),
      ],
    ];
  }

  Widget? _evidence(BuildContext context, Strings s) {
    final photos = <ThreadPhoto>[];
    final seen = <String>{};
    for (final m in _thread ?? const <ThreadMessage>[]) {
      for (final p in m.photos) {
        if (seen.add(p.id)) photos.add(p);
      }
    }
    if (photos.isEmpty) return null;
    return KeyedSubtree(
      key: const Key('support-evidence'),
      child: EvidencePhotos(
        load: () async => [
          for (final p in photos)
            EvidencePhoto(
              id: p.id,
              kindLabel: p.contentType.startsWith('image/') ? s['photoEvidence'] : p.contentType,
              sizeBytes: p.sizeBytes,
            ),
        ],
        viewUrl: (photoId) => widget.api.photoViewUrl(widget.request.id, photoId),
        title: s['supEvidence'],
        emptyText: s['dspNoMessages'],
        errorText: s['dirFailed'],
        retryLabel: s['retry'],
        viewFailedText: s['photoViewFailed'],
        closeLabel: s['close'],
      ),
    );
  }
}
