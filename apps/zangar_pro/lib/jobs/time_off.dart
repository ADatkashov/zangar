import 'jobs_transport.dart';

/// Whole days off of the specialist, both ends included (`TimeOff`, Asia/Almaty dates, no reason stored).
class ProTimeOff {
  const ProTimeOff({required this.id, required this.startsOn, required this.endsOn});

  factory ProTimeOff.fromJson(Map<String, dynamic> j) => ProTimeOff(
    id: j['id'] as String,
    startsOn: DateTime.parse(j['startsOn'] as String),
    endsOn: DateTime.parse(j['endsOn'] as String),
  );

  final String id;
  final DateTime startsOn;
  final DateTime endsOn;

  /// Counted in UTC so that a clock change never loses a day.
  int get days =>
      DateTime.utc(
        endsOn.year,
        endsOn.month,
        endsOn.day,
      ).difference(DateTime.utc(startsOn.year, startsOn.month, startsOn.day)).inDays +
      1;
}

/// `/pro/time-off`.
class TimeOffApi {
  const TimeOffApi(this.transport);

  final JobsTransport transport;

  Future<List<ProTimeOff>> list() async {
    final body = await transport.request('GET', 'time-off');
    return [for (final j in body as List<dynamic>) ProTimeOff.fromJson(j as Map<String, dynamic>)];
  }

  Future<ProTimeOff> add(DateTime startsOn, DateTime endsOn) async {
    final body = await transport.request(
      'POST',
      'time-off',
      body: {'startsOn': _date(startsOn), 'endsOn': _date(endsOn)},
      okStatus: 201,
    );
    return ProTimeOff.fromJson(body as Map<String, dynamic>);
  }

  Future<void> remove(String id) => transport.request('DELETE', 'time-off/$id', okStatus: 204);

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
