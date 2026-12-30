import 'package:zangar_design/zangar_design.dart';

ZStatusKind contentStatusKind(String status) => switch (status) {
  'approved' => ZStatusKind.success,
  'scheduled' => ZStatusKind.confirmed,
  'review_required' => ZStatusKind.pending,
  'rejected' => ZStatusKind.danger,
  _ => ZStatusKind.neutral,
};

/// Today in the business time zone (Asia/Almaty, UTC+5), the server's rule for calendar dates.
DateTime almatyToday() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5));
  return DateTime(now.year, now.month, now.day);
}
