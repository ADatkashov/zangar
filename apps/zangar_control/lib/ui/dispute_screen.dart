import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/dispute_cases_api.dart';
import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../orders/orders_api.dart';
import 'dispute_cards.dart';
import 'dispute_v31.dart';
import 'amount_format.dart';
import 'localization/dispute_v31_loc.dart';
import 'localization/loc.dart';
import 'order_chat_review_card.dart';
import 'ops/dispute_case_cards.dart';
import 'ops/dispute_decision_form.dart';
import 'wired/derive.dart';
import 'strings.dart';
import '../realtime/live.dart';

part 'dispute_screen_blocks.dart';

/// One dispute (ref 019): essence, order context, parties, both positions from the
/// thread, evidence photos, the review timeline, and the operator's decision.
/// The client side is never shown with identity — the control contract has none.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({
    super.key,
    required this.dispute,
    required this.api,
    this.cases,
    this.embedded = false,
    this.onDecided,
  });
  final Dispute dispute;
  final DisputesApi api;

  /// Overrides the dispute-case client derived from [api] (tests). With it the card shows the payment, evidence by author
  /// and the decision with an optional refund (slots 068-070).
  final DisputeCasesApi? cases;

  /// The record and its context as two panes inside the queue (Figma 127:245697), without a page of their own.
  final bool embedded;

  /// Embedded only: the case decision went through; the queue moves on.
  final ValueChanged<DisputeDecisionResult>? onDecided;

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
  final _outbox = MessageOutbox();
  String? _error;
  List<ThreadMessage>? _thread;
  bool _threadFailed = false;
  late final DisputeCasesApi? _cases = widget.cases ?? deriveDisputeCases(widget.api);
  DisputeCaseDetail? _case;
  bool _caseFailed = false;
  late final DisputeOrderSources? _sources = switch (_cases) {
    final DisputeOrderSources s => s,
    _ => null,
  };
  List<ControlEstimate>? _offers;
  bool _offersFailed = false;

  /// The card was read with the order still in progress. Its decision stays on screen in the queue until the operator
  /// moves on, so what happened to the order can be read.
  bool _unfinished = false;
  DisputeDecisionResult? _held;

  Dispute get _dispute => _case == null ? widget.dispute : disputeFromCase(_case!);

  @override
  void initState() {
    super.initState();
    _loadThread();
    _loadCase();
    _loadOffers();
  }

  Future<void> _loadOffers({bool quiet = false}) async {
    final sources = _sources;
    if (sources == null) return;
    if (!quiet) setState(() => _offersFailed = false);
    try {
      final offers = await sources.estimates(widget.dispute.bookingId);
      if (mounted) {
        setState(() {
          _offers = offers;
          _offersFailed = false;
        });
      }
    } catch (_) {
      if (mounted && !quiet) setState(() => _offersFailed = true);
    }
  }

  /// [quiet] (a live signal): a failed read keeps what is shown.
  Future<void> _loadCase({bool quiet = false}) async {
    final api = _cases;
    if (api == null) return;
    if (!quiet) setState(() => _caseFailed = false);
    try {
      final detail = await api.detail(widget.dispute.id);
      if (mounted) {
        setState(() {
          _case = detail;
          _caseFailed = false;
          _unfinished |= detail.orderStatus == 'in_progress';
        });
      }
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

  Future<void> _sendMessage() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sendingMessage) return;
    setState(() => _sendingMessage = true);
    try {
      await _outbox.send(widget.api, widget.dispute.id, body);
      _message.clear();
      await _loadThread();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _sendingMessage = false);
    }
  }

  /// «Запросить дополнительные данные»: the real channel is the dispute thread, so this moves the operator to its
  /// composer (position: executor/customer card) instead of faking a separate request flow.
  void _requestData() {
    Scrollable.ensureVisible(_messageKey.currentContext ?? context, duration: const Duration(milliseconds: 250));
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
      await widget.api.resolve(widget.dispute.id, outcome: _outcome, resolution: _resolution.text);
      if (mounted) nav.pop();
    } on ControlApiException catch (e) {
      if (!mounted) return;
      if (e.alreadyDecided || e.notFound) {
        nav.pop(); // the list reloads from the server and shows the truth
        return;
      }
      setState(() {
        _sending = false;
        _error = e.code == 'order_action_required' ? dv(context, 'actionRequired') : s['decideFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['decideFailed'];
      });
    }
  }

  String get _shortId => widget.dispute.id.length > 8 ? widget.dispute.id.substring(0, 8) : widget.dispute.id;

  void _decided(DisputeDecisionResult r) {
    final held = _unfinished && widget.onDecided != null;
    setState(() {
      _case = r.dispute;
      if (held) _held = r;
    });
    _loadOffers(quiet: true);
    if (held) return;
    final next = widget.onDecided;
    if (next != null) {
      next(r);
      return;
    }
    if (r.returnRequestedTenge <= 0) return;
    final text = '${Loc.of(context)['pay.dsp.requested']}: ${formatTenge(r.returnRequestedTenge)}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.disputeCase,
    bookingId: widget.dispute.bookingId,
    onRefresh: () => Future.wait([_loadThread(quiet: true), _loadCase(quiet: true), _loadOffers(quiet: true)]),
    child: v31Scope(_screen),
  );

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final d = _dispute;
    final detail = _case;
    final number = d.orderNumber.isEmpty ? '#$_shortId' : '№${d.orderNumber}';
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DisputeEssenceCard(dispute: d, openedBy: detail?.openedBy),
        const SizedBox(height: 12),
        if (detail == null)
          DisputeEvidenceCard(dispute: d, api: widget.api, thread: _thread, threadFailed: _threadFailed)
        else
          CaseEvidenceCard(detail: detail, api: widget.api),
        const SizedBox(height: 12),
        _threadBlock(context, s),
        if (_sources != null) ...[
          const SizedBox(height: 12),
          CaseOffersCard(items: _offers, failed: _offersFailed, onRetry: _loadOffers),
          if (AccessScope.can(context, Perm.chatReview)) ...[
            const SizedBox(height: 12),
            OrderChatReviewCard(orderId: d.bookingId, api: _sources.orderChat),
          ],
        ],
        const Divider(height: 25),
        _decisionBlock(context, s),
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DisputeOrderCard(dispute: d, slotOnly: detail != null),
        if (_cases == null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DisputeFinanceCard(dispute: d),
          )
        else if (detail == null)
          _caseState(s)
        else
          CaseFinanceCard(
            detail: detail,
            offered: _offers?.where((e) => e.status != 'withdrawn').lastOrNull?.amountTenge,
          ),
        const SizedBox(height: 12),
        DisputeTimelineCard(dispute: d, thread: _thread),
        const SizedBox(height: 12),
        Text(
          s['dspPartiesNote'],
          key: const Key('dispute-parties'),
          style: ZV31Text.caption.copyWith(color: z.inkMuted),
        ),
      ],
    );
    if (widget.embedded) {
      return Row(
        key: const Key('dispute-detail'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: V31Pane(child: SingleChildScrollView(child: main)),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: v31ContextWidth,
            child: V31Pane(child: SingleChildScrollView(child: side)),
          ),
        ],
      );
    }
    final title = '${s['dspDispute']} $number';
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          title,
          key: const Key('dispute-title'),
          style: ZV31Text.subtitle.copyWith(color: z.ink),
        ),
      ),
      body: ListView(
        key: const Key('dispute-detail'),
        padding: const EdgeInsets.all(16),
        children: [
          LayoutBuilder(
            builder: (context, bounds) => bounds.maxWidth < 900
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [main, const Divider(height: 33), side],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: V31Pane(child: main)),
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

  Widget _caseState(Strings s) => _caseFailed
      ? Column(
          key: const Key('dispute-case-error'),
          children: [
            Text(Loc.of(context)['op.failed']),
            TextButton(onPressed: _loadCase, child: Text(s['retry'])),
          ],
        )
      : const ZSkeleton(height: 72);

  Widget _decisionBlock(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final d = _dispute;
    final detail = _case;
    final canResolve = AccessScope.can(context, Perm.disputesResolve);
    // With the case backend the decision needs the loaded card; never fall back to the legacy call.
    final caseWait = _cases != null && detail == null;
    final requestData = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        key: const Key('request-data'),
        onPressed: _sending ? null : _requestData,
        icon: const Icon(Icons.chat_bubble_outline, size: 18),
        label: Text(s['dspRequestData']),
      ),
    );
    return Column(
      key: const Key('dispute-actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Heading(dv(context, 'decision')),
        const SizedBox(height: 4),
        if (d.isOpen && !canResolve)
          Text(
            s['oaNoPerm'],
            key: const Key('dispute-no-permission'),
            style: ZV31Text.body.copyWith(color: z.inkMuted),
          )
        else if (d.isOpen && caseWait)
          _caseState(s)
        else if (d.isOpen && detail != null) ...[
          CaseDecisionForm(api: _cases!, detail: detail, onDecided: _decided, onStale: _loadCase),
          const SizedBox(height: 4),
          requestData,
        ] else if (d.isOpen) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              V31Choice(
                key: const Key('outcome-resolved'),
                label: dv(context, 'forClient'),
                selected: _outcome == DisputeOutcome.resolved,
                onSelected: _sending ? null : (_) => setState(() => _outcome = DisputeOutcome.resolved),
              ),
              V31Choice(
                key: const Key('outcome-rejected'),
                label: dv(context, 'reject'),
                selected: _outcome == DisputeOutcome.rejected,
                onSelected: _sending ? null : (_) => setState(() => _outcome = DisputeOutcome.rejected),
              ),
            ],
          ),
          const SizedBox(height: 12),
          V31Field(
            label: dv(context, 'explain'),
            child: TextField(
              key: const Key('resolution'),
              controller: _resolution,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(counterText: ''),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const Key('decide-error'),
              style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('decide'),
            onPressed: _sending ? null : _decide,
            child: Text(dv(context, 'submit')),
          ),
          const SizedBox(height: 4),
          requestData,
        ] else ...[
          V31Message(
            author: [
              dv(context, switch (d.status) {
                DisputeStatus.resolved => 'upheld',
                DisputeStatus.rejected => 'turnedDown',
                _ => 'withdrawnDispute',
              }),
              if (d.resolvedAt != null) formatWhen(s.lang, d.resolvedAt!),
            ].join(' · '),
            body: _outcomeText(context),
            bodyKey: const Key('dispute-resolution'),
          ),
          if ((detail?.resolvedByName ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${Loc.of(context)['op.dsp.decidedBy']}: ${detail!.resolvedByName}',
                style: ZV31Text.caption.copyWith(color: z.inkMuted),
              ),
            ),
          if (_held != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                key: const Key('dispute-next'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(200, 48)),
                onPressed: () => widget.onDecided!(_held!),
                child: Text(dv(context, 'next')),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
