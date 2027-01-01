import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/models.dart';
import 'calendar_format.dart';
import 'order_presentation.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

enum CalendarOrderChoice { open, reschedule }

/// The sheet over a booking of the day (BZ-V3-065). Returns what to do next, or null when closed.
Future<CalendarOrderChoice?> showCalendarOrderSheet(BuildContext context, Order order, {required bool canReschedule}) =>
    showModalBottomSheet<CalendarOrderChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => V31WorkTheme(child: _OrderSheet(order: order, canReschedule: canReschedule)),
    );

class _OrderSheet extends StatelessWidget {
  const _OrderSheet({required this.order, required this.canReschedule});

  final Order order;
  final bool canReschedule;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final end = endOf(order);
    final time = end == null ? clockText(order.slot) : '${clockText(order.slot)}–${clockText(end)}';
    final who = order.specialistName == null ? s['calUnassigned'] : shortName(order.specialistName!);
    final destination = MapDestination.tryParse(order.latitude, order.longitude);
    final address = order.street.trim().isEmpty ? null : orderAddress(s, order);
    return SingleChildScrollView(
      key: const Key('calendar-order-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, ZSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(order.serviceTitle, style: ZV31Text.title.copyWith(color: z.ink))),
                    const SizedBox(height: 2),
                    Text('$time · $who', style: ZV31Text.body.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
              IconButton(
                key: const Key('calendar-sheet-close'),
                tooltip: s['close'],
                onPressed: () => Navigator.pop(context),
                style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
                icon: Icon(Icons.close, color: z.ink),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Align(alignment: Alignment.centerLeft, child: ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status))),
          if (address != null || destination != null)
            ZV31ListRow(
              key: const Key('calendar-sheet-map'),
              title: address ?? MapStrings.of(context)['showOnMap'],
              subtitle: address == null ? null : MapStrings.of(context)['showOnMap'],
              icon: ZV31Glyph.mapPin,
              onTap: () => openInMaps(context, action: MapAction.show, destination: destination, address: address),
            ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('calendar-sheet-open'),
            onPressed: () => Navigator.pop(context, CalendarOrderChoice.open),
            child: Text(s['calOpenOrder']),
          ),
          if (canReschedule)
            TextButton(
              key: const Key('calendar-sheet-reschedule'),
              onPressed: () => Navigator.pop(context, CalendarOrderChoice.reschedule),
              child: Text(s['reschedule']),
            ),
        ],
      ),
    );
  }
}
