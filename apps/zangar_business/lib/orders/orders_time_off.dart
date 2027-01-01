part of 'orders_api.dart';

/// Whole days (city calendar, both ends included) on which a specialist does not work. The server stores no reason.
class DaysOff {
  const DaysOff({required this.id, required this.startsOn, required this.endsOn});
  final String id;
  final DateTime startsOn;
  final DateTime endsOn;

  static DaysOff fromJson(Map<String, dynamic> j) =>
      DaysOff(id: j['id'] as String, startsOn: DateTime.parse(j['startsOn'] as String), endsOn: DateTime.parse(j['endsOn'] as String));
}

/// Days off of one own specialist (`/partner/specialists/{id}/time-off`): reading needs SCHEDULE_READ, changing SCHEDULE_WRITE.
abstract interface class SpecialistTimeOffApi {
  /// Current and future periods.
  Future<List<DaysOff>> daysOffOf(String specialistId);

  /// 422 `invalid_time_off`, 409 `too_many_periods`. Orders already assigned inside the period stay assigned.
  Future<void> addDaysOff(String specialistId, DateTime startsOn, DateTime endsOn);

  /// 404 `time_off_not_found` when it is already gone.
  Future<void> removeDaysOff(String specialistId, String id);
}

mixin _HttpTimeOff implements SpecialistTimeOffApi {
  Future<Object?> _json(http.BaseRequest Function() build, {Set<int> ok});
  http.Request _req(String method, String path);

  String _timeOffPath(String specialistId) => '/api/v1/partner/specialists/$specialistId/time-off';

  static String _date(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

  @override
  Future<List<DaysOff>> daysOffOf(String specialistId) async {
    final body = await _json(() => _req('GET', _timeOffPath(specialistId)));
    return [for (final j in body as List<dynamic>) DaysOff.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<void> addDaysOff(String specialistId, DateTime startsOn, DateTime endsOn) => _json(
      () => _req('POST', _timeOffPath(specialistId))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'startsOn': _date(startsOn), 'endsOn': _date(endsOn)}),
      ok: const {201});

  @override
  Future<void> removeDaysOff(String specialistId, String id) =>
      _json(() => _req('DELETE', '${_timeOffPath(specialistId)}/$id'), ok: const {204});
}
