import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'slot_picker.dart';

/// A new time for the same services and specialist.
class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({super.key, required this.store, required this.item});
  final BeautyStore store;
  final ClientAppointment item;

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> {
  BeautySlot? _slot;
  bool _busy = false;
  int _version = 0;

  List<String> get _serviceIds {
    final visit = widget.item.visit;
    return visit.items.isEmpty ? [visit.serviceId] : [for (final i in visit.items) i.serviceId];
  }

  Future<void> _move() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final store = widget.store;
    final a = widget.item.visit;
    // Closes this screen only: after Back the client is already elsewhere.
    void close() {
      if (route?.isCurrent ?? false) navigator.pop();
    }

    setState(() => _busy = true);
    try {
      await store.api.reschedule(a.id, _slot!.wire, expectedVersion: a.version);
      unawaited(store.loadAppointments());
      close();
    } on BeautyException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
      if (!mounted) return;
      // A changed booking is re-read by the screen below; a lost time only needs fresh times.
      if (e.code == 'stale_version' || e.code == 'invalid_state') return close();
      setState(() {
        _busy = false;
        _slot = null;
        _version++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return BeautyPage(
      bottom: (context) {
        final u = context.hpx;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(u(37), u(14), u(37), u(14)),
            child: BeautyButton(key: const Key('reschedule-confirm'), label: s['beRescheduleConfirm'], busy: _busy, onPressed: _slot == null ? null : _move),
          ),
        );
      },
      builder: (context) => ListView(children: [
        ZCheckoutHeader(title: s['beRescheduleTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
        beautySectionTitle(context, widget.item.visit.fullTitle),
        SlotPicker(
          key: ValueKey(_version),
          load: (day) => widget.store.api.rescheduleSlots(widget.item.visit.id, day),
          serviceIds: _serviceIds,
          specialistId: widget.item.visit.specialistId,
          selected: _slot,
          onSelected: (slot) => setState(() => _slot = slot),
        ),
      ]),
    );
  }
}
