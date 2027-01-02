import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/route_guard.dart';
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
    void close() => closeRoute(navigator, route);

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
    final visit = widget.item.visit;
    return BeautyPage(
      bottom: (context) => BeautyDock(
        child: BeautyButton(key: const Key('reschedule-confirm'), label: s['beRescheduleConfirm'], busy: _busy, onPressed: _slot == null ? null : _move),
      ),
      builder: (context) {
        final z = ZV31.of(context);
        return Column(children: [
          beautyAppBar(context, '${s['beRescheduleTitle']} №${visit.number}', s['detailsBack']),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: BeautyCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
                    Text(visit.fullTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
                      Text(s['beNow'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                      Text(visitTimeText(s, visit.start), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    ]),
                  ]),
                ),
              ),
              SlotPicker(
                key: ValueKey(_version),
                load: (day) => widget.store.api.rescheduleSlots(visit.id, day),
                serviceIds: _serviceIds,
                specialistId: visit.specialistId,
                selected: _slot,
                onSelected: (slot) => setState(() => _slot = slot),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}
