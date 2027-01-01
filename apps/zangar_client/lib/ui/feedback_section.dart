import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import '../orders/order_parts.dart';
import '../orders/orders_models.dart' show OrderCardData;
import '../orders/orders_widgets.dart' show GradientPill;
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

/// Open a dispute on an order in progress or completed (ref 16, full page): service card, reason radio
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
  static const _maxDescription = 1000;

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
        _error = s[switch ((e.status, e.code)) { (409, 'dispute_open') => 'fbDisputeExists', (409, 'invalid_state') => 'orActionState', _ => 'fbFailed' }];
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
    final z = ZV31.of(context);
    return UnsavedChangesGuard(listenable: _description, dirty: () => !_sending && _description.text.trim().isNotEmpty, child: Scaffold(
      backgroundColor: z.bg,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Column(children: [
              ZCheckoutHeader(title: s['disputeScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                  OrderHeading(s['disputeReasonTitle'], top: 0),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final r in widget.order?.status == BookingStatus.inProgress ? DisputeReason.values : _disputeReasonOrder)
                      OrderPill(key: Key('reason-${r.name}'), label: reasonLabel(s, r), selected: _reason == r, onTap: _sending ? null : () => setState(() => _reason = r)),
                  ]),
                  const SizedBox(height: 20),
                  Text(s['disputeDescriptionLabel'], style: ZV31Text.label.copyWith(color: z.inkMuted)),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('fb-description'),
                    controller: _description,
                    maxLength: _maxDescription,
                    maxLines: 5,
                    minLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => _error != null ? setState(() => _error = null) : null,
                    style: ZV31Text.body.copyWith(color: z.ink),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s['fbDescription'],
                      hintMaxLines: 3,
                      hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
                      enabledBorder: _error == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide(color: z.dangerFg, width: 1.8)),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _description,
                      builder: (_, v, _) => Text('${v.text.characters.length} / $_maxDescription', key: const Key('fb-counter'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                    ),
                  ),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, key: const Key('fb-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg))),
                  const SizedBox(height: 12),
                  Text(s[widget.order?.status == BookingStatus.inProgress ? 'a1FormNote' : 'disputeReviewNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
              ),
              OrderDock(children: [GradientPill(key: const Key('fb-dispute-submit'), label: s['disputeSend'], busy: _sending, onPressed: _sending ? null : _send)]),
            ]),
          );
        }),
      ),
    ));
  }
}
