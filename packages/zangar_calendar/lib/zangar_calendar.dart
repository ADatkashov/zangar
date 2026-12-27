import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Service-city wall time must not be interpreted in the phone's time zone.
Map<String, Object>? calendarEvent(String title, DateTime start, DateTime? end) {
  if (end == null || !end.isAfter(start) || title.trim().isEmpty) return null;
  int instant(DateTime t) => DateTime.parse(CityTime.toWire(t)).millisecondsSinceEpoch;
  return {'title': title.trim(), 'start': instant(start), 'end': instant(end)};
}

class BookingCalendarButton extends StatefulWidget {
  const BookingCalendarButton({super.key, required this.title, required this.start, required this.end});
  final String title;
  final DateTime start;
  final DateTime? end;

  @override
  State<BookingCalendarButton> createState() => _BookingCalendarButtonState();
}

class _BookingCalendarButtonState extends State<BookingCalendarButton> {
  static const _channel = MethodChannel('kz.zangar/calendar');
  bool _opening = false;

  Future<void> _edit(Map<String, Object> event, String unavailable) async {
    if (_opening) return;
    setState(() => _opening = true);
    var opened = false;
    try {
      opened = await _channel.invokeMethod<bool>('edit', event) ?? false;
    } on MissingPluginException {
      opened = false;
    } on PlatformException {
      opened = false;
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(unavailable)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = calendarEvent(widget.title, widget.start, widget.end);
    if (event == null || !widget.start.isAfter(CityTime.now())) return const SizedBox.shrink();
    final labels = switch (Localizations.localeOf(context).languageCode) {
      'en' => ('Add to calendar', 'Calendar editor unavailable'),
      'kk' => ('Күнтізбеге қосу', 'Күнтізбе редакторы қолжетімсіз'),
      _ => ('Добавить в календарь', 'Редактор календаря недоступен'),
    };
    return TextButton.icon(
      key: const Key('booking-calendar'),
      onPressed: _opening ? null : () => _edit(event, labels.$2),
      icon: const Icon(Icons.event_outlined),
      label: Text(labels.$1),
    );
  }
}
