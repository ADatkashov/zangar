import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/scope.dart';
import '../shell/support_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final waiting = _doc?.lines.any((l) => l.status == 'proposed') ?? false;
    return RealtimeRefresh(topics: const {RealtimeTopics.order}, bookingId: widget.orderId, onRefresh: () async {
      if (!_busy) await _load(silent: true);
    }, child: Scaffold(
      key: const Key('estimate-screen'),
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final d = _doc;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: waiting ? s['orDocApprovalTitle'] : s['orDocEstimateTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: _missing
                      ? Padding(padding: EdgeInsets.all(u(60)), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.description_outlined, size: u(120), color: c.hint),
                          SizedBox(height: u(20)),
                          Text(s['orDocMissing'], key: const Key('estimate-missing'), style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink)),
                          SizedBox(height: u(10)),
                          Text(s['orDocMissingSub'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
                        ])))
                      : _failed
                          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(s['orHLoadFailed']), TextButton(onPressed: _load, child: Text(s['retry']))]))
                          : d == null
                              ? const Center(child: CircularProgressIndicator())
                              : ListView(key: const Key('estimate-list'), padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)), children: [
                                  _HeaderCard(doc: d, waiting: waiting),
                                  if (d.masterName != null) ...[SizedBox(height: u(24)), _MasterRow(doc: d)],
                                  SizedBox(height: u(24)),
                                  _EstimateCard(doc: d, busy: _busy, onReject: (l) => _decide(l, false)),
                                ]),
                ),
                if (waiting && _doc != null)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        GradientPill(key: const Key('estimate-confirm'), label: s['orDocConfirmAll'], busy: _busy, onPressed: _busy ? null : _confirmAll),
                        SizedBox(height: u(20)),
                        ZSoftButton(buttonKey: const Key('estimate-discuss'), label: s['orDocDiscuss'], onPressed: _busy ? null : _discuss),
                      ]),
                    ),
                  ),
              ]),
            );
          }),
        );
      }),
    ));
  }
}

BoxDecoration _cardDeco(ZHomeColors c, double Function(double) u) =>
    BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(32)), border: Border.all(color: c.cardBorder, width: 1.2));

/// Ref 12 header: service tile, title, order number and the «estimate from the master» pill while a decision is pending.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.doc, required this.waiting});
  final EstimateDocumentData doc;
  final bool waiting;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(28)),
      decoration: _cardDeco(c, u),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: u(120), height: u(120), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(24))), child: Icon(Icons.description_outlined, size: u(56), color: c.accent)),
        SizedBox(width: u(22)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(doc.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
            SizedBox(height: u(6)),
            Text(s['orNumber'].replaceAll('{n}', doc.orderNumber), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint)),
          ]),
        ),
        if (waiting) ...[
          SizedBox(width: u(12)),
          Flexible(
            fit: FlexFit.loose,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(8)),
              decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(30))),
              child: Text(s['orDocFromMaster'], maxLines: 2, textAlign: TextAlign.center, style: zHomeText(size: u(22), weight: FontWeight.w700, color: c.accent, height: 1.15)),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Master row (ref 12): initial avatar, name, role and the issue time. The master's chat message of the mock is not part of the
/// contract, so it is not drawn.
class _MasterRow extends StatelessWidget {
  const _MasterRow({required this.doc});
  final EstimateDocumentData doc;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final name = doc.masterName!;
    return Container(
      padding: EdgeInsets.all(u(24)),
      decoration: _cardDeco(c, u),
      child: Row(children: [
        Container(
          width: u(84),
          height: u(84),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
          child: Text(name.isEmpty ? '' : name.characters.first.toUpperCase(), style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.accent)),
        ),
        SizedBox(width: u(20)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
            Text(s['orDocMasterRole'], style: zHomeText(size: u(26), color: c.hint)),
          ]),
        ),
        if (doc.issuedAt != null) Text(dateTimeText(s, doc.issuedAt!), style: zHomeText(size: u(24), color: c.hint)),
      ]),
    );
  }
}

/// The estimate itself: icon rows with amounts, the total of the lines that still count (proposed + approved) and the note.
class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.doc, required this.busy, required this.onReject});
  final EstimateDocumentData doc;
  final bool busy;
  final ValueChanged<EstimateLineData> onReject;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final total = doc.lines.where((l) => l.status == 'proposed' || l.status == 'approved').fold<int>(0, (a, l) => a + l.amount);
    final waiting = doc.lines.any((l) => l.status == 'proposed');
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: _cardDeco(c, u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['orDocEstimateTitle'], style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink)),
        SizedBox(height: u(20)),
        for (final l in doc.lines) _LineRow(line: l, busy: busy, onReject: () => onReject(l)),
        Divider(height: u(32), color: c.cardBorder),
        Row(children: [
          Expanded(child: Text(s['orDocSum'], style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink))),
          Text(formatPrice(total), key: const Key('estimate-total'), style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.price)),
        ]),
        if (waiting) ...[
          SizedBox(height: u(20)),
          Container(
            padding: EdgeInsets.all(u(22)),
            decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(24))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: u(40), color: c.accent),
              SizedBox(width: u(16)),
              Expanded(child: Text(s['orDocNote'], style: zHomeText(size: u(26), color: c.ink, height: 1.3))),
            ]),
          ),
        ],
      ]),
    );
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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final status = switch (line.status) { 'approved' => s['orDocApproved'], 'rejected' => s['orDocRejected'], 'withdrawn' => s['orDocWithdrawn'], _ => s['orDocProposed'] };
    final dim = line.status == 'rejected' || line.status == 'withdrawn';
    return Padding(
      padding: EdgeInsets.only(bottom: u(22)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: u(64),
          height: u(64),
          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(18))),
          child: Icon(line.extra ? Icons.add_box_outlined : Icons.build_outlined, size: u(36), color: c.accent),
        ),
        SizedBox(width: u(20)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.extra ? '${s['orDocExtra']}: ${line.title}' : line.title, style: zHomeText(size: u(28), weight: FontWeight.w600, color: dim ? c.hint : c.ink, height: 1.25)),
            if (line.note != null && line.note!.isNotEmpty) Text(line.note!, style: zHomeText(size: u(25), color: c.hint, height: 1.3)),
            Text(status, style: zHomeText(size: u(25), weight: FontWeight.w700, color: line.status == 'proposed' ? c.accent : c.hint)),
          ]),
        ),
        SizedBox(width: u(12)),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(formatPrice(line.amount), style: zHomeText(size: u(28), weight: FontWeight.w800, color: dim ? c.hint : c.ink)),
          if (line.status == 'proposed')
            InkWell(
              key: Key('estimate-reject-${line.id}'),
              onTap: busy ? null : onReject,
              child: Padding(padding: EdgeInsets.symmetric(vertical: u(8)), child: Text(s['orDocReject'], style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.hint))),
            ),
        ]),
      ]),
    );
  }
}
