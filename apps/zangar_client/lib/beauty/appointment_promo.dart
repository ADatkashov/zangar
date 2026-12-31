import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'beauty_store.dart';
import 'promo_box.dart';

/// The promo code of a booked visit, changeable until the client says they paid. Absent when codes are switched off and
/// none is applied.
class AppointmentPromo extends StatefulWidget {
  const AppointmentPromo({super.key, required this.store, required this.item, required this.onChanged});
  final BeautyStore store;
  final ClientAppointment item;
  final Future<void> Function() onChanged;

  @override
  State<AppointmentPromo> createState() => _AppointmentPromoState();
}

class _AppointmentPromoState extends State<AppointmentPromo> {
  bool _enabled = false;

  Appointment get _visit => widget.item.visit;

  bool get _open => !const {'cancelled', 'declined', 'no_show'}.contains(_visit.status) && !const {'processing', 'succeeded'}.contains(_visit.paymentStatus);

  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  /// A re-read visit keeps this widget, so a code being typed survives it; a removed code asks about the switch again.
  @override
  void didUpdateWidget(AppointmentPromo old) {
    super.didUpdateWidget(old);
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    if (!_enabled && _open && _visit.promoCode == null && !_visit.priceFrom) unawaited(_load());
  }

  Future<void> _load() async {
    final enabled = await widget.store.api.promoEnabled();
    if (mounted && enabled) setState(() => _enabled = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_visit.promoCode == null && !_enabled) return const SizedBox.shrink();
    return PromoBox(
      code: _visit.promoCode,
      discount: _visit.discount,
      payable: _visit.payable,
      editable: _open,
      onApply: (code) async {
        await widget.store.api.applyPromo(_visit.id, code);
        await widget.onChanged();
      },
      onRemove: () async {
        await widget.store.api.removePromo(_visit.id);
        await widget.onChanged();
      },
    );
  }
}
