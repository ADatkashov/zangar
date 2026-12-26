/// Service times are shown on the wall clock of the service city, never on the phone's.
///
/// Values are plain [DateTime]s whose fields are that wall clock. The server states the city's offset in its
/// timestamps (`...+05:00`); a few answers carry the same instant in UTC (`Z`), which is converted with the offset
/// the server last stated. One service city at a time: a second time zone needs the offset on every value.
abstract final class CityTime {
  /// Almaty, UTC+5, no daylight saving: used until a server answer states its own offset.
  static const defaultOffset = Duration(hours: 5);

  static Duration _offset = defaultOffset;

  /// The city offset the server stated last.
  static Duration get offset => _offset;

  /// Back to [defaultOffset]; for tests.
  static void reset() => _offset = defaultOffset;

  static final _wire = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)(?::\d\d(?:\.\d+)?)?(?:(Z)|([+-])(\d\d):?(\d\d))?$');

  /// The city wall clock (to the minute) of a timestamp on the wire.
  static DateTime parse(String iso) => tryParse(iso) ?? (throw FormatException('bad time: $iso'));

  static DateTime? tryParse(String? iso) {
    final m = iso == null ? null : _wire.firstMatch(iso);
    if (m == null) return null;
    final written = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
    final sign = m[7];
    final stated = sign == null
        ? Duration.zero
        : Duration(hours: int.parse(m[8]!), minutes: int.parse(m[9]!)) * (sign == '-' ? -1 : 1);
    if (stated != Duration.zero) {
      _offset = stated;
      return written;
    }
    // No offset: already a wall clock. UTC: the instant, moved to the city.
    if (m[6] == null && sign == null) return written;
    return fromInstant(DateTime.utc(written.year, written.month, written.day, written.hour, written.minute));
  }

  /// The city wall clock of an instant.
  static DateTime fromInstant(DateTime instant) {
    final u = instant.toUtc().add(_offset);
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second, u.millisecond);
  }

  /// "Now" in the service city: what a wall-clock slot, deadline or "today" is compared with.
  static DateTime now() => fromInstant(DateTime.now());

  /// A wall clock picked for the city, as written on the wire with the city's offset.
  static String toWire(DateTime wall) {
    String p(int n) => n.toString().padLeft(2, '0');
    final minutes = _offset.inMinutes.abs();
    return '${wall.year.toString().padLeft(4, '0')}-${p(wall.month)}-${p(wall.day)}T${p(wall.hour)}:${p(wall.minute)}:00'
        '${_offset.isNegative ? '-' : '+'}${p(minutes ~/ 60)}:${p(minutes % 60)}';
  }
}
