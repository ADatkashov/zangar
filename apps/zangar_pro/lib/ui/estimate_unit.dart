import '../jobs/estimate_line.dart';
import 'strings.dart';

/// The label of a stored unit in the app language; a unit this version does not know is shown as stored.
String unitLabel(Strings s, String unit) => switch (unit) {
  unitPieces => s['unit_pcs'],
  unitService => s['unit_service'],
  unitMetre => s['unit_m'],
  unitSet => s['unit_set'],
  _ => unit,
};
