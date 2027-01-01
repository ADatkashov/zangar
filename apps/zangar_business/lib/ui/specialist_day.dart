import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';

/// The team's bookings around one order's day, taken from the partner bookings list.
class SpecialistDays {
  const SpecialistDays._(this.slot, this.end, this._others, this.busyUntil);

  static final empty = SpecialistDays._(DateTime(2000), DateTime(2000), const {}, const {});

  factory SpecialistDays.of(List<Order> orders, Order order) {
    final slot = order.slot;
    final end = slot.add(Duration(minutes: order.slotMinutes ?? 60));
    final others = <String, List<(DateTime, DateTime)>>{};
    final busy = <String, DateTime>{};
    for (final o in orders) {
      final id = o.specialistId;
      if (id == null || o.id == order.id || o.status == OrderStatus.cancelled || o.status == OrderStatus.declined) continue;
      final oEnd = o.slot.add(Duration(minutes: o.slotMinutes ?? 60));
      if (o.slot.year == slot.year && o.slot.month == slot.month && o.slot.day == slot.day) (others[id] ??= []).add((o.slot, oEnd));
      // A finished order no longer blocks anyone.
      if (o.status != OrderStatus.completed && o.slot.isBefore(end) && oEnd.isAfter(slot)) {
        final current = busy[id];
        if (current == null || oEnd.isAfter(current)) busy[id] = oEnd;
      }
    }
    return SpecialistDays._(slot, end, others, busy);
  }

  final DateTime slot;
  final DateTime end;
  final Map<String, List<(DateTime, DateTime)>> _others;
  final Map<String, DateTime> busyUntil;

  List<(DateTime, DateTime)> on(String specialistId) => _others[specialistId] ?? const [];

  double _hour(DateTime t) => t.difference(DateTime(slot.year, slot.month, slot.day)).inMinutes / 60;

  Iterable<(DateTime, DateTime)> get _all => [(slot, end), for (final list in _others.values) ...list];

  /// The bar shows 09:00–19:00 and widens when a booking of the day falls outside it.
  int get from => _all.fold(9, (h, e) => _hour(e.$1).floor() < h ? _hour(e.$1).floor().clamp(0, 23) : h);
  int get to => _all.fold(19, (h, e) => _hour(e.$2).ceil() > h ? _hour(e.$2).ceil().clamp(1, 24) : h);
}

/// Grey segments are the specialist's other orders of the day, the accent one is this order.
class SpecialistDayBar extends StatelessWidget {
  const SpecialistDayBar({super.key, required this.days, required this.specialistId});

  final SpecialistDays days;
  final String specialistId;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return CustomPaint(
      size: const Size(double.infinity, 8),
      painter: _DayPainter(days, specialistId, track: z.surfaceAlt, other: z.inkMuted, own: z.primary),
    );
  }
}

class _DayPainter extends CustomPainter {
  _DayPainter(this.days, this.specialistId, {required this.track, required this.other, required this.own});

  final SpecialistDays days;
  final String specialistId;
  final Color track;
  final Color other;
  final Color own;

  @override
  void paint(Canvas canvas, Size size) {
    void segment(double a, double b, Color color) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(a * size.width, 0, b * size.width, size.height), const Radius.circular(4)), Paint()..color = color);
    }

    segment(0, 1, track);
    if (days == SpecialistDays.empty) return;
    final from = days.from, span = days.to - from;
    double at(DateTime t) => ((days._hour(t) - from) / span).clamp(0.0, 1.0);
    for (final (a, b) in days.on(specialistId)) {
      segment(at(a), at(b), other);
    }
    segment(at(days.slot), at(days.end), own);
  }

  @override
  bool shouldRepaint(_DayPainter old) => old.days != days || old.specialistId != specialistId || old.track != track;
}
