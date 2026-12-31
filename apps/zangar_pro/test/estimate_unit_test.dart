import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/jobs/estimate_line.dart';
import 'package:zangar_pro/ui/estimate_unit.dart';
import 'package:zangar_pro/ui/strings.dart';

void main() {
  test('stored units are shown in the app language; an unknown one stays as stored', () {
    expect([for (final u in estimateUnits) unitLabel(Strings('en'), u)], ['pcs', 'service', 'm', 'set']);
    expect(unitLabel(Strings('kk'), unitService), 'қызмет');
    expect(unitLabel(Strings('en'), 'кг'), 'кг');
  });
}
