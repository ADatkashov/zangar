import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/scope.dart';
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
  bool _missing = false;
  bool _failed = false;
  bool _busy = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final d = await OrdersScope.of(context).api.estimateDocument(widget.orderId, lang: Strings.of(context).lang);
      if (mounted) setState(() => _doc = d);
    } on BookingApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.status == 404) {
          _missing = true;
        } else {
          _failed = true;
        }
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _decide(EstimateLineData line, bool approve) async {
    if (_busy) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = BookingScope.of(context).api;
    setState(() => _busy = true);
    try {
      await api.decidePrice(widget.orderId, line.id, approve: approve);
      await _load();
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(s['orActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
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
                ZCheckoutHeader(title: s['orDocEstimateTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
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
                              : ListView(padding: EdgeInsets.fromLTRB(u(45), u(24), u(45), u(40)), children: [
                                  Text(s['orNumber'].replaceAll('{n}', d.orderNumber), style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
                                  Text(d.serviceTitle, style: zHomeText(size: u(30), color: c.hint)),
                                  if (d.masterName != null) Text('${s['orHMaster']}: ${d.masterName}', style: zHomeText(size: u(28), color: c.hint)),
                                  if (d.issuedAt != null) Text(s['orDocIssued'].replaceAll('{d}', dateTimeText(s, d.issuedAt!)), style: zHomeText(size: u(26), color: c.hint)),
                                  SizedBox(height: u(24)),
                                  for (final l in d.lines) _Line(line: l, busy: _busy, onDecide: (a) => _decide(l, a)),
                                  SizedBox(height: u(16)),
                                  Row(children: [
                                    Expanded(child: Text(s['orDocTotal'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink))),
                                    Text(formatPrice(d.approvedTotal), key: const Key('estimate-total'), style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.price)),
                                  ]),
                                ]),
                ),
              ]),
            );
          }),
        );
      }),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.line, required this.busy, required this.onDecide});
  final EstimateLineData line;
  final bool busy;
  final ValueChanged<bool> onDecide;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final status = switch (line.status) { 'approved' => s['orDocApproved'], 'rejected' => s['orDocRejected'], 'withdrawn' => s['orDocWithdrawn'], _ => s['orDocProposed'] };
    return Container(
      margin: EdgeInsets.only(bottom: u(20)),
      padding: EdgeInsets.all(u(28)),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(32)), border: Border.all(color: c.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(line.extra ? '${s['orDocExtra']}: ${line.title}' : line.title, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.25))),
          Text(formatPrice(line.amount), style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.price)),
        ]),
        if (line.note != null && line.note!.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(6)), child: Text(line.note!, style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
        SizedBox(height: u(10)),
        Text(status, style: zHomeText(size: u(26), weight: FontWeight.w700, color: line.status == 'proposed' ? c.accent : c.hint)),
        if (line.status == 'proposed') ...[
          SizedBox(height: u(16)),
          Row(children: [
            Expanded(child: GradientPill(key: Key('estimate-approve-${line.id}'), label: s['orDocApprove'], compact: true, onPressed: busy ? null : () => onDecide(true))),
            SizedBox(width: u(16)),
            Expanded(child: ZSoftButton(buttonKey: Key('estimate-reject-${line.id}'), label: s['orDocReject'], onPressed: busy ? null : () => onDecide(false))),
          ]),
        ],
      ]),
    );
  }
}
