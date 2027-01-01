import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/scope.dart';
import '../shell/support_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'order_parts.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'scope.dart';

/// The estimate as a document: every line the master proposed with its status. While a line waits for the customer's decision
/// the screen offers approve / reject (the same server endpoints as before). Nothing is shown that the server did not return.
class EstimateScreen extends StatefulWidget {
  const EstimateScreen({super.key, required this.orderId});
  final String orderId;
  @override
  State<EstimateScreen> createState() => _EstimateScreenState();
}

class _EstimateScreenState extends State<EstimateScreen> {
  EstimateDocumentData? _doc;

  /// Price revision of each line of [_doc]; sent with a decision so a price changed since is refused.
  Map<String, int?> _revisions = const {};
  bool _missing = false;
  bool _failed = false;
  bool _busy = false;
  bool _started = false;
  int _seq = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _failed = false);
    final seq = ++_seq;
    final orders = OrdersScope.of(context).api;
    final booking = BookingScope.of(context).api;
    final lang = Strings.of(context).lang;
    try {
      // The revisions are read first: a change between the two reads is then refused, never approved unseen.
      final prices = await booking.prices(widget.orderId);
      final d = await orders.estimateDocument(widget.orderId, lang: lang);
      if (mounted && seq == _seq) {
        setState(() {
          _doc = d;
          _revisions = {for (final p in prices) p.id: p.revision};
          _missing = false;
          _failed = false;
        });
      }
    } on BookingApiException catch (e) {
      if (!mounted || silent || seq != _seq) return;
      setState(() {
        if (e.status == 404) {
          _missing = true;
        } else {
          _failed = true;
        }
      });
    } on Object {
      if (mounted && !silent && seq == _seq) setState(() => _failed = true);
    }
  }

  Future<void> _decide(EstimateLineData line, bool approve) async {
    if (_busy) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = BookingScope.of(context).api;
    setState(() => _busy = true);
    try {
      await api.decidePrice(widget.orderId, line.id, approve: approve, revision: _revisions[line.id]);
      await _load();
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s[_failureKey(e)])));
      if (_revised(e)) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Ref 12 «Подтвердить смету»: approves every line still waiting for the customer through the same per-line server endpoint.
  Future<void> _confirmAll() async {
    final d = _doc;
    if (_busy || d == null) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = BookingScope.of(context).api;
    setState(() => _busy = true);
    try {
      for (final l in d.lines.where((l) => l.status == 'proposed')) {
        await api.decidePrice(widget.orderId, l.id, approve: true, revision: _revisions[l.id]);
      }
    } on Object catch (e) {
      // The rest is not confirmed: the reload below shows the new price for the customer to read first.
      messenger.showSnackBar(SnackBar(content: Text(s[_failureKey(e)])));
    }
    try {
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static bool _revised(Object e) => e is BookingApiException && e.code == 'estimate_revised';

  static String _failureKey(Object e) => _revised(e) ? 'orPriceRevised' : 'orActionFailed';

  void _discuss() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportScreen()));

  /// A refusal is confirmed first: the master then may not do that work.
  Future<void> _askReject(EstimateLineData line) async {
    final s = Strings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        final z = ZV31.of(context);
        return AlertDialog(
          title: Text(s['orDeclinePriceTitle']),
          content: Text(s['orDeclinePriceBody']),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton(
                key: const Key('estimate-reject-yes'),
                style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(s['orDocReject']),
              ),
              TextButton(key: const Key('estimate-reject-no'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['detailsBack'])),
            ]),
          ],
        );
      },
    );
    if (ok == true && mounted) await _decide(line, false);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final waiting = _doc?.lines.any((l) => l.status == 'proposed') ?? false;
    return RealtimeRefresh(topics: const {RealtimeTopics.order}, bookingId: widget.orderId, onRefresh: () async {
      if (!_busy) await _load(silent: true);
    }, child: Scaffold(
      key: const Key('estimate-screen'),
      backgroundColor: z.bg,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final d = _doc;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: waiting ? s['orDocApprovalTitle'] : s['orDocEstimateTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: _missing
                      ? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.description_outlined, size: 48, color: z.inkMuted),
                          const SizedBox(height: 12),
                          Text(s['orDocMissing'], key: const Key('estimate-missing'), textAlign: TextAlign.center, style: ZV31Text.title.copyWith(color: z.ink)),
                          const SizedBox(height: 6),
                          Text(s['orDocMissingSub'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                        ])))
                      : _failed
                          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(s['orHLoadFailed']), TextButton(onPressed: _load, child: Text(s['retry']))]))
                          : d == null
                              ? const Center(child: CircularProgressIndicator())
                              : ListView(key: const Key('estimate-list'), padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                                  Text(s['orDocFromMaster'], style: ZV31Text.headline.copyWith(color: z.ink)),
                                  const SizedBox(height: 4),
                                  Text('${s['orNumber'].replaceAll('{n}', d.orderNumber)} · ${d.serviceTitle}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                                  if (d.masterName case final name?)
                                    ZV31ListRow(title: name, subtitle: d.issuedAt == null ? s['orDocMasterRole'] : '${s['orDocMasterRole']} · ${dateTimeText(s, d.issuedAt!)}', leading: OrderAvatar(name: name)),
                                  const SizedBox(height: 8),
                                  _EstimateCard(doc: d, busy: _busy, onReject: _askReject),
                                ]),
                ),
                if (waiting && _doc != null)
                  OrderDock(children: [
                    GradientPill(key: const Key('estimate-confirm'), label: s['orDocConfirmAll'], busy: _busy, onPressed: _busy ? null : _confirmAll),
                    TextButton(key: const Key('estimate-discuss'), onPressed: _busy ? null : _discuss, child: Text(s['orDocDiscuss'], textAlign: TextAlign.center)),
                  ]),
              ]),
            );
          }),
        );
      }),
    ));
  }
}

/// The estimate itself: the lines, the total of the lines that still count (proposed + approved) and the note.
class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.doc, required this.busy, required this.onReject});
  final EstimateDocumentData doc;
  final bool busy;
  final ValueChanged<EstimateLineData> onReject;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final total = doc.lines.where((l) => l.status == 'proposed' || l.status == 'approved').fold<int>(0, (a, l) => a + l.amount);
    final waiting = doc.lines.any((l) => l.status == 'proposed');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            for (final l in doc.lines) _LineRow(line: l, busy: busy, onReject: () => onReject(l)),
            const Divider(height: 16),
            Row(children: [
              Expanded(child: Text(s['orDocSum'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
              Text(formatPrice(total), key: const Key('estimate-total'), style: ZV31Text.title.copyWith(color: z.ink)),
            ]),
          ]),
        ),
      ),
      if (waiting) Padding(padding: const EdgeInsets.only(top: 10), child: Text(s['orDocNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted))),
    ]);
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.busy, required this.onReject});
  final EstimateLineData line;
  final bool busy;
  final VoidCallback onReject;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final status = switch (line.status) { 'approved' => s['orDocApproved'], 'rejected' => s['orDocRejected'], 'withdrawn' => s['orDocWithdrawn'], _ => s['orDocProposed'] };
    final dim = line.status == 'rejected' || line.status == 'withdrawn';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.extra ? '${s['orDocExtra']}: ${line.title}' : line.title, style: ZV31Text.body.copyWith(color: dim ? z.inkMuted : z.ink)),
            if (line.note != null && line.note!.isNotEmpty) Text(line.note!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            Text(status, style: ZV31Text.caption.copyWith(color: line.status == 'proposed' ? z.onPrimarySoft : z.inkMuted)),
          ]),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(formatPrice(line.amount), style: ZV31Text.bodyStrong.copyWith(color: dim ? z.inkMuted : z.ink)),
          if (line.status == 'proposed') TextButton(key: Key('estimate-reject-${line.id}'), onPressed: busy ? null : onReject, child: Text(s['orDocReject'])),
        ]),
      ]),
    );
  }
}
