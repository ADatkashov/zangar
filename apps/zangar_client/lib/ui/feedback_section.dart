import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import '../orders/order_sheets.dart' show OrderInfoPlate, OrderServiceSummaryCard;
import '../orders/orders_models.dart' show OrderCardData;
import '../orders/orders_widgets.dart' show GradientPill;
import 'ref_colors.dart';
import 'strings.dart';
import 'unsaved_guard.dart';

String reasonLabel(Strings s, DisputeReason r) => switch (r) {
      DisputeReason.price => s['fbReasonPrice'],
      DisputeReason.quality => s['fbReasonQuality'],
      DisputeReason.noShow => s['fbReasonNoShow'],
      DisputeReason.damage => s['fbReasonDamage'],
      DisputeReason.other => s['fbReasonOther'],
    };

/// The reference order of the dispute reasons (ref 16): work not done first.
const _disputeReasonOrder = [DisputeReason.noShow, DisputeReason.quality, DisputeReason.price, DisputeReason.damage, DisputeReason.other];

/// Open a dispute on a completed order (ref 16, full page): service card, reason radio
/// list, description with counter, review info plate, pinned send. Photos attach to the
/// thread after creation — the open-dispute contract carries no photoIds, so no fake
/// attach tile is shown here.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.bookingId, this.order, this.initialReason = DisputeReason.noShow});

  final String bookingId;

  /// Display-only summary of the disputed order (photo/title/number/status).
  final OrderCardData? order;

  /// Preselected reason (a payment problem opens with "price").
  final DisputeReason initialReason;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  static const _maxDescription = 500; // reference counter; the server allows 1000.

  late DisputeReason _reason = widget.initialReason;
  final _description = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final api = BookingScope.of(context).api;
    if (_description.text.trim().isEmpty) {
      setState(() => _error = s['fbDescriptionRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await api.openDispute(widget.bookingId, reason: _reason, description: _description.text);
      if (mounted) nav.pop();
    } on BookingApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        // The text stays on screen: nothing was recorded, the open dispute is continued from the order history.
        _error = s[e.status == 409 && e.code == 'dispute_open' ? 'fbDisputeExists' : 'fbFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return UnsavedChangesGuard(listenable: _description, dirty: () => !_sending && _description.text.trim().isNotEmpty, child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  ZCheckoutHeader(title: s['disputeScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                      children: [
                        if (widget.order != null) ...[
                          OrderServiceSummaryCard(order: widget.order!),
                          SizedBox(height: u(36)),
                        ],
                        Text(s['disputeReasonTitle'], style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
                        SizedBox(height: u(20)),
                        Container(
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(u(32)),
                            border: Border.all(color: c.cardBorder, width: 1.2),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < _disputeReasonOrder.length; i++) ...[
                                if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                                Semantics(
                                  button: true,
                                  selected: _reason == _disputeReasonOrder[i],
                                  label: reasonLabel(s, _disputeReasonOrder[i]),
                                  child: InkWell(
                                    key: Key('reason-${_disputeReasonOrder[i].name}'),
                                    borderRadius: BorderRadius.circular(u(32)),
                                    onTap: _sending ? null : () => setState(() => _reason = _disputeReasonOrder[i]),
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(28)),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: u(52),
                                            height: u(52),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: _reason == _disputeReasonOrder[i] ? c.accent : null,
                                              border: Border.all(color: _reason == _disputeReasonOrder[i] ? c.accent : c.dotIdle, width: 2.5),
                                            ),
                                            child: _reason == _disputeReasonOrder[i]
                                                ? Center(child: Container(width: u(20), height: u(20), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)))
                                                : null,
                                          ),
                                          SizedBox(width: u(22)),
                                          Expanded(
                                            child: Text(
                                              reasonLabel(s, _disputeReasonOrder[i]),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: zHomeText(size: u(30), color: c.ink, height: 1.25),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: u(36)),
                        Text(s['disputeDescriptionLabel'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
                        SizedBox(height: u(18)),
                        Container(
                          padding: EdgeInsets.fromLTRB(u(30), u(24), u(30), u(18)),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(u(32)),
                            border: Border.all(color: _error != null ? refDanger : c.cardBorder, width: _error != null ? 1.8 : 1.2),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                key: const Key('fb-description'),
                                controller: _description,
                                maxLength: _maxDescription,
                                maxLines: 5,
                                minLines: 3,
                                textCapitalization: TextCapitalization.sentences,
                                onChanged: (_) => _error != null ? setState(() => _error = null) : null,
                                style: zHomeText(size: u(30), color: c.ink, height: 1.35),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  counterText: '',
                                  hintText: s['fbDescription'],
                                  hintStyle: zHomeText(size: u(29), color: c.hint, height: 1.35),
                                ),
                              ),
                              SizedBox(height: u(10)),
                              Align(
                                alignment: Alignment.centerRight,
                                child: ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _description,
                                  builder: (_, v, _) => Text('${v.text.characters.length} / $_maxDescription', key: const Key('fb-counter'), style: zHomeText(size: u(25), color: c.hint)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_error != null) ...[
                          SizedBox(height: u(14)),
                          Text(_error!, key: const Key('fb-error'), style: zHomeText(size: u(27), color: refDanger, height: 1.3)),
                        ],
                        SizedBox(height: u(32)),
                        OrderInfoPlate(text: s['disputeReviewNote']),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: GradientPill(key: const Key('fb-dispute-submit'), label: s['disputeSend'], busy: _sending, onPressed: _sending ? null : _send),
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    ));
  }
}
