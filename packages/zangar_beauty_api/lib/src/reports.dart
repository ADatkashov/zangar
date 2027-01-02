import 'salon.dart';

/// One specialist's totals of a finance report.
class SpecialistTotals {
  const SpecialistTotals(this.id, this.name, this.completed, this.bookedMinutes, this.received);
  final String id;
  final String name;
  final int completed;
  final int bookedMinutes;
  final int received;

  static SpecialistTotals fromJson(Map<String, dynamic> j) => SpecialistTotals(j['specialistId'] as String,
      j['name'] as String, j['completedVisits'] as int, j['bookedMinutes'] as int, j['receivedTenge'] as int);
}

/// The server's totals of a period (visit dates).
class FinanceReport {
  const FinanceReport({
    required this.received,
    required this.completedVisits,
    required this.completedValue,
    required this.unpaidVisits,
    required this.unpaidValue,
    required this.uniqueClients,
    required this.returningClients,
    required this.specialists,
  });
  final int received;
  final int completedVisits;
  final int completedValue;
  final int unpaidVisits;
  final int unpaidValue;
  final int uniqueClients;
  final int returningClients;
  final List<SpecialistTotals> specialists;

  static FinanceReport fromJson(Map<String, dynamic> j) => FinanceReport(
        received: j['receivedTenge'] as int,
        completedVisits: j['completedVisits'] as int,
        completedValue: j['completedValueTenge'] as int,
        unpaidVisits: j['unpaidVisits'] as int,
        unpaidValue: j['unpaidValueTenge'] as int,
        uniqueClients: j['uniqueClients'] as int,
        returningClients: j['returningClients'] as int,
        specialists: [for (final s in j['specialists'] as List? ?? const []) SpecialistTotals.fromJson(s as Map<String, dynamic>)],
      );
}

/// A specialist's own weekly hours and breaks; no days means the salon's hours.
class SpecialistSchedule {
  const SpecialistSchedule(this.days, this.breaks);
  final List<WorkingDay> days;
  final List<WorkingDay> breaks;

  static SpecialistSchedule fromJson(Map<String, dynamic> j) => SpecialistSchedule(
        [for (final d in j['days'] as List? ?? const []) WorkingDay.fromJson(d as Map<String, dynamic>)],
        [for (final d in j['breaks'] as List? ?? const []) WorkingDay.fromJson(d as Map<String, dynamic>)],
      );
}
