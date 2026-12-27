import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import 'support_bubble.dart';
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
  });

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
      if (mounted) setState(() { _thread = thread; _threadFailed = false; });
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
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.support, onRefresh: () => _loadThread(quiet: true), child: _screen(context));

  Widget _screen(BuildContext context) {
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
          SupportBubble(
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
              SupportBubble(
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
    final item = widget.queueItem;
    final slaApi = widget.sla;
    final triage = item == null || slaApi == null
        ? null
        : SupportTriageCard(item: item, api: slaApi);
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
                    if (triage != null) ...[
                      const SizedBox(height: ZSpace.md),
                      triage,
                    ],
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
                        if (triage != null) ...[
                          const SizedBox(height: ZSpace.md),
                          triage,
                        ],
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
