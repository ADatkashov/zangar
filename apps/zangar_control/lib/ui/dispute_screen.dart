import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import 'queue_screen.dart' show disputeBadge, reasonLabel;
import 'strings.dart';

/// One dispute (ref 019): essence, order context, parties, both positions from the
/// thread, evidence photos, the review timeline, and the operator's decision.
/// The client side is never shown with identity — the control contract has none.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.dispute, required this.api});
  final Dispute dispute;
  final DisputesApi api;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  DisputeOutcome _outcome = DisputeOutcome.resolved;
  final _resolution = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  bool _sendingMessage = false;
  String? _error;
  List<ThreadMessage>? _thread;
  bool _threadFailed = false;
  int _position = 0; // 0 = customer, 1 = specialist

  @override
  void initState() {
    super.initState();
    _loadThread();
  }

  @override
  void dispose() {
    _resolution.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadThread() async {
    setState(() => _threadFailed = false);
    try {
      final thread = await widget.api.messages(widget.dispute.id);
      if (mounted) setState(() => _thread = thread);
    } catch (_) {
      if (mounted) setState(() => _threadFailed = true);
    }
  }

  Future<void> _sendMessage() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sendingMessage) return;
    setState(() => _sendingMessage = true);
    try {
      await widget.api.sendMessage(widget.dispute.id, body);
      _message.clear();
      await _loadThread();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.of(context)['dirActionFailed'])),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingMessage = false);
    }
  }

  Future<void> _decide() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    if (_resolution.text.trim().isEmpty) {
      setState(() => _error = s['resolutionRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.resolve(
        widget.dispute.id,
        outcome: _outcome,
        resolution: _resolution.text,
      );
      if (mounted) nav.pop();
    } on ControlApiException catch (e) {
      if (!mounted) return;
      if (e.alreadyDecided || e.notFound) {
        nav.pop(); // the list reloads from the server and shows the truth
        return;
      }
      setState(() {
        _sending = false;
        _error = s['decideFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['decideFailed'];
      });
    }
  }

  String get _shortId => widget.dispute.id.length > 8
      ? widget.dispute.id.substring(0, 8)
      : widget.dispute.id;

  String _money(int amount) {
    final digits = '$amount';
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
      grouped.write(digits[i]);
    }
    return '$grouped ₸';
  }

  String _priceText(Strings s) {
    final amount = widget.dispute.priceFrom;
    if (amount == null) return '—';
    final symbol = (widget.dispute.currency ?? 'KZT') == 'KZT'
        ? '₸'
        : widget.dispute.currency!;
    final grouped = _money(amount).replaceAll(' ₸', '');
    return widget.dispute.priceType == 'from'
        ? '${s['priceFromPrefix']} $grouped $symbol'
        : '$grouped $symbol';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = widget.dispute;
    final (kind, badgeLabel) = disputeBadge(s, d);
    final essence = ZCard(
      key: const Key('dispute-essence'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.flag_outlined,
              color: Color(0xFF7939E4),
              size: 24,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['dspEssence'],
                  style: t.titleSmall?.copyWith(color: z.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  d.description,
                  key: const Key('dispute-description'),
                  style: t.bodyLarge,
                ),
                Text(
                  '${reasonLabel(s, d.reason)} · ${formatWhen(s.lang, d.createdAt)}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                s['odTabStatuses'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: 4),
              ZStatusBadge(kind: kind, label: badgeLabel),
            ],
          ),
        ],
      ),
    );
    final orderCard = ZCard(
      key: const Key('dispute-order'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.receipt_outlined, s['dspOrder']),
          const SizedBox(height: ZSpace.sm),
          if (d.orderNumber.isNotEmpty)
            Text(
              d.orderNumber,
              style: t.titleMedium?.copyWith(
                color: const Color(0xFF7939E4),
                fontWeight: FontWeight.w700,
              ),
            ),
          _row(s['dspService'], d.serviceTitle.isEmpty ? '—' : d.serviceTitle),
          _row(s['dspCost'], _priceText(s)),
          _row(
            s['dspDoneAt'],
            d.completedAt == null
                ? (d.slot == null ? '—' : formatWhen(s.lang, d.slot!))
                : formatWhen(s.lang, d.completedAt!),
          ),
        ],
      ),
    );
    final partiesCard = ZCard(
      key: const Key('dispute-parties'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.people_outline, s['dspParties']),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFF7939E4)
                    .withValues(alpha: 0.14),
                child: Text(
                  (d.specialistName ?? '').trim().isEmpty
                      ? '—'
                      : d.specialistName!.trim().substring(0, 1),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7939E4),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['dspExecutor'],
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    Text(
                      d.specialistName ?? d.partnerName,
                      style: t.titleSmall,
                    ),
                    Text(
                      d.partnerName,
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            s['dspPartiesNote'],
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
    final actionsCard = ZCard(
      key: const Key('dispute-actions'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['dspActions'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (d.isOpen) ...[
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                ChoiceChip(
                  key: const Key('outcome-resolved'),
                  label: Text(s['outcomeResolved']),
                  selected: _outcome == DisputeOutcome.resolved,
                  onSelected: _sending
                      ? null
                      : (_) =>
                            setState(() => _outcome = DisputeOutcome.resolved),
                ),
                ChoiceChip(
                  key: const Key('outcome-rejected'),
                  label: Text(s['outcomeRejected']),
                  selected: _outcome == DisputeOutcome.rejected,
                  onSelected: _sending
                      ? null
                      : (_) =>
                            setState(() => _outcome = DisputeOutcome.rejected),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            TextField(
              key: const Key('resolution'),
              controller: _resolution,
              maxLength: 1000,
              maxLines: 4,
              decoration: InputDecoration(labelText: s['resolutionLabel']),
            ),
            if (_error != null) ...[
              const SizedBox(height: ZSpace.sm),
              Text(
                _error!,
                key: const Key('decide-error'),
                style: t.bodyMedium?.copyWith(
                  color: z.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: ZSpace.md),
            FilledButton(
              key: const Key('decide'),
              onPressed: _sending ? null : _decide,
              child: Text(s['dspDecide']),
            ),
          ] else ...[
            ZStatusBadge(kind: kind, label: badgeLabel),
            if ((d.resolution ?? '').isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Text(d.resolution!, key: const Key('dispute-resolution')),
            ],
            if (d.resolvedAt != null)
              Text(
                formatWhen(s.lang, d.resolvedAt!),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
          ],
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text('#$_shortId')),
      body: ListView(
        key: const Key('dispute-detail'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            '${s['dspOrder']}: ${d.orderNumber.isNotEmpty ? d.orderNumber : d.bookingId}',
            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            '${s['opened']}: ${formatWhen(s.lang, d.createdAt)} · ${reasonLabel(s, d.reason)}',
            key: const Key('dispute-reason'),
            style: t.bodyMedium?.copyWith(color: z.muted),
          ),
          const SizedBox(height: ZSpace.md),
          LayoutBuilder(
            builder: (context, bounds) {
              if (bounds.maxWidth < 900) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    essence,
                    const SizedBox(height: ZSpace.md),
                    orderCard,
                    const SizedBox(height: ZSpace.md),
                    partiesCard,
                    const SizedBox(height: ZSpace.md),
                    _positionsCard(s),
                    const SizedBox(height: ZSpace.md),
                    _evidenceCard(s),
                    const SizedBox(height: ZSpace.md),
                    actionsCard,
                    const SizedBox(height: ZSpace.md),
                    _timelineCard(s),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        essence,
                        const SizedBox(height: ZSpace.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: orderCard),
                            const SizedBox(width: ZSpace.md),
                            Expanded(child: partiesCard),
                          ],
                        ),
                        const SizedBox(height: ZSpace.md),
                        _positionsCard(s),
                        const SizedBox(height: ZSpace.md),
                        _evidenceCard(s),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  SizedBox(
                    width: 330,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        actionsCard,
                        const SizedBox(height: ZSpace.md),
                        _timelineCard(s),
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

  Widget _cardTitle(IconData icon, String title) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: const Color(0xFF7939E4)),
        const SizedBox(width: ZSpace.xs),
        Expanded(child: Text(title, style: t.titleSmall)),
      ],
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

  List<ThreadMessage> _byRole(String role) => [
    for (final m in _thread ?? const <ThreadMessage>[])
      if (m.authorRole == role) m,
  ];

  Widget _positionsCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = widget.dispute;
    final messages = _position == 0 ? _byRole('consumer') : _byRole('pro');
    return ZCard(
      key: const Key('dispute-positions'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitle(Icons.chat_bubble_outline, s['dspParties']),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [
              ChoiceChip(
                key: const Key('pos-client'),
                label: Text(s['dspClientPos']),
                selected: _position == 0,
                onSelected: (_) => setState(() => _position = 0),
              ),
              ChoiceChip(
                key: const Key('pos-pro'),
                label: Text(s['dspProPos']),
                selected: _position == 1,
                onSelected: (_) => setState(() => _position = 1),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          if (_threadFailed)
            Row(
              children: [
                Expanded(
                  child: Text(
                    s['dirFailed'],
                    style: TextStyle(color: z.danger),
                  ),
                ),
                TextButton(onPressed: _loadThread, child: Text(s['retry'])),
              ],
            )
          else if (_position == 0)
            Text(
              d.description,
              key: const Key('dispute-description'),
              style: t.bodyMedium,
            ),
          if (messages.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            for (final m in messages) ...[
              Text(m.body, style: t.bodyMedium),
              Text(
                formatWhen(s.lang, m.createdAt),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: ZSpace.sm),
            ],
          ] else if (_thread != null && !_threadFailed) ...[
            const SizedBox(height: ZSpace.xs),
            Text(
              s['dspNoMessages'],
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ],
          if (d.isOpen) ...[
            const SizedBox(height: ZSpace.md),
            TextField(
              key: const Key('dispute-message-input'),
              controller: _message,
              maxLength: 1000,
              maxLines: 3,
              decoration: InputDecoration(labelText: s['dspWriteMsg']),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const Key('dispute-message-send'),
                onPressed: _sendingMessage ? null : _sendMessage,
                child: Text(s['dspSend']),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _evidenceCard(Strings s) {
    final photos = <ThreadPhoto>[];
    final seen = <String>{};
    for (final m in _thread ?? const <ThreadMessage>[]) {
      for (final p in m.photos) {
        if (seen.add(p.id)) photos.add(p);
      }
    }
    return ZCard(
      key: const Key('dispute-evidence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitle(
            Icons.attach_file,
            '${s['dspEvidence']} (${photos.length})',
          ),
          const SizedBox(height: ZSpace.md),
          if (_thread == null && !_threadFailed)
            const ZSkeleton(height: 96)
          else if (photos.isEmpty)
            Text(
              s['dspNoMessages'],
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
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
                  widget.api.photoViewUrl(widget.dispute.id, photoId),
              title: s['dspEvidence'],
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

  Widget _timelineCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = widget.dispute;
    final proMessages = _byRole('pro');
    final firstPro = proMessages.isEmpty ? null : proMessages.first.createdAt;
    final steps = <(String, DateTime?, bool)>[
      (s['dspStepCreated'], d.createdAt, true),
      (s['dspStepProReply'], firstPro, firstPro != null),
      (s['dspStepReview'], firstPro ?? d.createdAt, d.isOpen),
      (s['dspStepDecision'], d.resolvedAt, !d.isOpen),
    ];
    return ZCard(
      key: const Key('dispute-timeline'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.chat_bubble_outline, s['dspTimeline']),
          const SizedBox(height: ZSpace.md),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].$3
                        ? const Color(0xFF7939E4)
                        : Colors.transparent,
                    border: Border.all(
                      color: steps[i].$3 ? const Color(0xFF7939E4) : z.outline,
                      width: 2,
                    ),
                  ),
                  child: steps[i].$3
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$1,
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (steps[i].$2 != null)
                        Text(
                          formatWhen(s.lang, steps[i].$2!),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      if (i == steps.length - 1 &&
                          (d.resolution ?? '').isNotEmpty)
                        Text(d.resolution!, style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1)
              Container(
                width: 2,
                height: 18,
                margin: const EdgeInsets.only(left: 12),
                color: z.outline,
              ),
          ],
        ],
      ),
    );
  }
}
