import 'models.dart';

/// The specialist's own weekly hours from `GET /api/v1/pro/schedule` (`ownDays`; empty: no personal limit).
abstract interface class OwnHoursApi {
  Future<List<ProScheduleDay>> ownSchedule();
}

/// The days the specialist works: their own weekly hours inside the company's ones. Without own hours the
/// company's schedule stands; null or empty means neither sets hours (every day within each offer's hours).
List<ProScheduleDay>? workingDays(List<ProScheduleDay>? company, List<ProScheduleDay> own) {
  if (own.isEmpty) return company;
  if (company == null || company.isEmpty) return own;
  String later(String a, String b) => a.compareTo(b) >= 0 ? a : b;
  String earlier(String a, String b) => a.compareTo(b) <= 0 ? a : b;
  return [
    for (final o in own)
      for (final c in company)
        if (c.weekday == o.weekday && later(o.start, c.start).compareTo(earlier(o.end, c.end)) < 0)
          ProScheduleDay(weekday: o.weekday, start: later(o.start, c.start), end: earlier(o.end, c.end)),
  ];
}
