import 'package:zangar_design/zangar_design.dart';

ZStatusKind leadStageKind(String stage) => switch (stage) {
  'ACTIVE' || 'RETAINED' => ZStatusKind.success,
  'LOST' => ZStatusKind.danger,
  'NEW_LEAD' => ZStatusKind.neutral,
  _ => ZStatusKind.pending,
};
