enum EstimateLineKind { service, material }

/// Server bounds of an estimate (home-services `JobDtos` / `EstimateService`); checked here only to answer early.
const maxEstimateQty = 100000;
const maxUnitPriceTenge = 10000000;
const maxEstimateTotalTenge = 10000000;

/// Unit values as they are stored on the server; labels are localised where shown.
const unitPieces = 'шт';
const unitService = 'услуга';
const unitMetre = 'м';
const unitSet = 'компл.';
const estimateUnits = [unitPieces, unitService, unitMetre, unitSet];

/// Job times are Asia/Almaty wall clock (UTC+5, no daylight saving).
const jobUtcOffset = Duration(hours: 5);

/// One priced position of an estimate. Whole tenge only: total = qty * unitPriceTenge (checked by the server).
class EstimateLine {
  const EstimateLine({
    required this.kind,
    required this.title,
    required this.qty,
    required this.unit,
    required this.unitPriceTenge,
    this.id,
  });
  final String? id;
  final EstimateLineKind kind;
  final String title;
  final int qty;
  final String unit;
  final int unitPriceTenge;

  int get totalTenge => qty * unitPriceTenge;
}
