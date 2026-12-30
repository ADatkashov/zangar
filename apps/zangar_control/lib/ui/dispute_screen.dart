import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/dispute_cases_api.dart';
import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import 'dispute_cards.dart';
import 'dispute_presentation.dart';
import 'amount_format.dart';
import 'localization/loc.dart';
import 'ops/dispute_case_cards.dart';
import 'ops/dispute_decision_form.dart';
import 'wired/derive.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// One dispute (ref 019): essence, order context, parties, both positions from the
/// thread, evidence photos, the review timeline, and the operator's decision.
/// The client side is never shown with identity — the control contract has none.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.dispute, required this.api, this.cases});
  final Dispute dispute;
  final DisputesApi api;

  /// Overrides the dispute-case client derived from [api] (tests). With it the card shows the payment, evidence by author
  /// and the decision with an optional refund (slots 068-070).
  final DisputeCasesApi? cases;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  DisputeOutcome _outcome = DisputeOutcome.resolved;
  final _resolution = TextEditingController();
  final _message = TextEditingController();
  final _messageFocus = FocusNode();
  final _messageKey = GlobalKey();
  bool _sending = false;
  bool _sendingMessage = false;
  String? _pendingId, _pendingSignature;
  String? _error;
  List<ThreadMessage>? _thread;
  bool _threadFailed = false;
  int _position = 0; // 0 = customer, 1 = specialist
  late final DisputeCasesApi? _cases = widget.cases ?? deriveDisputeCases(widget.api);
  DisputeCaseDetail? _case;
  bool _caseFailed = false;

  Dispute get _dispute => _case == null ? widget.dispute : disputeFromCase(_case!);

  @override
  void initState() {
    super.initState();
    _loadThread();
    _loadCase();
  }

  /// [quiet] (a live signal): a failed read keeps what is shown.
  Future<void> _loadCase({bool quiet = false}) async {
    final api = _cases;
    if (api == null) return;
    if (!quiet) setState(() => _caseFailed = false);
    try {
      final detail = await api.detail(widget.dispute.id);
      if (mounted) setState(() { _case = detail; _caseFailed = false; });
    } catch (_) {
      if (mounted && !quiet) setState(() => _caseFailed = true);
    }
  }

  @override
  void dispose() {
    _resolution.dispose();
    _message.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  Future<void> _loadThread({bool quiet = false}) async {
    if (!quiet) setState(() => _threadFailed = false);
    try {
      final thread = await widget.api.messages(widget.dispute.id);
      if (mounted) setState(() { _thread = thread; _threadFailed = false; });
    } catch (_) {
      if (mounted && !quiet) setState(() => _threadFailed = true);
    }
  }

  Future<void> _sendMessage() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sendingMessage) return;
    setState(() => _sendingMessage = true);
    try {
      // The same text keeps its id until the server answers, so a retry after a lost answer is not a second message.
      // The id lives with the screen: it never outlives the operator's session.
      final signature = '${widget.dispute.id}\n$body';
      if (signature != _pendingSignature) {
        _pendingSignature = signature;
        _pendingId = HttpDisputesApi.requestUuid();
      }
      await widget.api.sendMessage(widget.dispute.id, body, id: _pendingId);
      _pendingSignature = null;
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

  /// «Запросить дополнительные данные»: the real channel is the dispute thread, so this moves the operator to its
  /// composer (position: executor/customer card) instead of faking a separate request flow.
  void _requestData() {
    Scrollable.ensureVisible(
      _messageKey.currentContext ?? context,
      duration: const Duration(milliseconds: 250),
    );
    _messageFocus.requestFocus();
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

  void _decided(DisputeDecisionResult r) {
    setState(() => _case = r.dispute);
    if (r.returnRequestedTenge <= 0) return;
    final text = '${Loc.of(context)['pay.dsp.requested']}: ${formatTenge(r.returnRequestedTenge)}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.disputeCase,
    bookingId: widget.dispute.bookingId,
    onRefresh: () => Future.wait([_loadThread(quiet: true), _loadCase(quiet: true)]),
    child: _screen(context),
  );

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = _dispute;
    final detail = _case;
    final (kind, badgeLabel) = disputeBadge(s, d);
    final essence = DisputeEssenceCard(dispute: d);
    final orderCard = DisputeOrderCard(dispute: d);
    final partiesCard = DisputePartiesCard(dispute: d);
    final canResolve = AccessScope.can(context, Perm.disputesResolve);
    // With the case backend the decision and finance blocks need the loaded card; never fall back to the legacy call.
    final caseWait = _cases != null && detail == null;
    final caseState = _caseFailed
        ? ZCard(
            key: const Key('dispute-case-error'),
            child: Column(
              children: [
                Text(Loc.of(context)['op.failed']),
                TextButton(onPressed: _loadCase, child: Text(s['retry'])),
              ],
            ),
          )
        : const ZSkeleton(height: 96);
    final financeCard = _cases == null
        ? DisputeFinanceCard(dispute: d)
        : detail == null
        ? caseState
        : CaseFinanceCard(detail: detail);
    final evidenceCard = detail == null
        ? DisputeEvidenceCard(dispute: d, api: widget.api, thread: _thread, threadFailed: _threadFailed)
        : CaseEvidenceCard(detail: detail, api: widget.api);
    final actionsCard = ZCard(
      key: const Key('dispute-actions'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['dspActions'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (d.isOpen && !canResolve)
            Text(
              s['oaNoPerm'],
              key: const Key('dispute-no-permission'),
              style: t.bodyMedium?.copyWith(color: z.muted),
            )
          else if (d.isOpen && caseWait)
            caseState
          else if (d.isOpen && detail != null) ...[
            CaseDecisionForm(
              api: _cases!,
              detail: detail,
              onDecided: _decided,
              onStale: _loadCase,
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton.icon(
              key: const Key('request-data'),
              onPressed: _requestData,
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(s['dspRequestData']),
            ),
          ] else if (d.isOpen) ...[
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
            const SizedBox(height: ZSpace.sm),
            OutlinedButton.icon(
              key: const Key('request-data'),
              onPressed: _sending ? null : _requestData,
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(s['dspRequestData']),
            ),
          ] else ...[
            ZStatusBadge(kind: kind, label: badgeLabel),
            if ((d.resolution ?? '').isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Text(d.resolution!, key: const Key('dispute-resolution')),
            ],
            if ((detail?.resolvedByName ?? '').isNotEmpty)
              Text('${Loc.of(context)['op.dsp.decidedBy']}: ${detail!.resolvedByName}'),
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
      appBar: AppBar(), // the heading is in the body (ref 019): no second title
      body: ListView(
        key: const Key('dispute-detail'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            '${s['dspDispute']} #$_shortId',
            key: const Key('dispute-title'),
            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            '${s['dspOrderMeta']} ${d.orderNumber.isNotEmpty ? d.orderNumber : d.bookingId} · ${s['opened']} ${formatWhen(s.lang, d.createdAt)}',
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
                    financeCard,
                    const SizedBox(height: ZSpace.md),
                    _positionsCard(s),
                    const SizedBox(height: ZSpace.md),
                    evidenceCard,
                    const SizedBox(height: ZSpace.md),
                    actionsCard,
                    const SizedBox(height: ZSpace.md),
                    DisputeTimelineCard(dispute: d, thread: _thread),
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
                        financeCard,
                        const SizedBox(height: ZSpace.md),
                        _positionsCard(s),
                        const SizedBox(height: ZSpace.md),
                        evidenceCard,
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
                        DisputeTimelineCard(dispute: d, thread: _thread),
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

  Widget _cardTitle(IconData icon, String title) =>
      disputeCardTitle(context, icon, title);

  List<ThreadMessage> _byRole(String role) => [
    for (final m in _thread ?? const <ThreadMessage>[])
      if (m.authorRole == role) m,
  ];

  Widget _positionsCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = _dispute;
    final messages = _position == 0 ? _byRole('consumer') : _byRole('pro');
    return ZCard(
      key: const Key('dispute-positions'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitle(Icons.chat_bubble_outline, s['dspPositionsTitle']),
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
          if (d.isOpen && AccessScope.can(context, Perm.disputesResolve)) ...[
            SizedBox(key: _messageKey, height: ZSpace.md),
            TextField(
              key: const Key('dispute-message-input'),
              controller: _message,
              focusNode: _messageFocus,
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
}
