import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/admin/admin_errors.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/ui/localization/admin_en.dart';
import 'package:zangar_control/ui/localization/admin_kk.dart';
import 'package:zangar_control/ui/localization/admin_ru.dart';

void main() {
  test('every API failure maps to a known localization key', () {
    const cases = {
      ControlApiException(403, 'forbidden'): 'er.forbidden',
      ControlApiException(404, 'operator_not_found'): 'er.operator_not_found',
      ControlApiException(404, 'client_not_found'): 'er.client_not_found',
      ControlApiException(404, 'http_404'): 'er.not_found',
      ControlApiException(409, 'operator_exists'): 'er.operator_exists',
      ControlApiException(409, 'self_change_forbidden'): 'er.self_change_forbidden',
      ControlApiException(409, 'last_super_admin'): 'er.last_super_admin',
      ControlApiException(409, 'bootstrap_subject'): 'er.bootstrap_subject',
      ControlApiException(409, 'operator_subject'): 'er.operator_subject',
      ControlApiException(409, 'something_new'): 'er.conflict',
      ControlApiException(422, 'invalid_clients_query'): 'er.validation',
      ControlApiException(400, 'validation_failed'): 'er.validation',
      ControlApiException(500, 'http_500'): 'er.generic',
    };
    for (final e in cases.entries) {
      expect(adminErrorKey(e.key), e.value, reason: '${e.key.status} ${e.key.code}');
      for (final map in [adminRu, adminKk, adminEn]) {
        expect(map.containsKey(e.value), isTrue, reason: e.value);
      }
    }
    expect(adminErrorKey(StateError('offline')), 'er.generic');
  });

  test('RU, KK and EN define the same keys and no value is empty', () {
    expect(adminKk.keys.toSet(), adminRu.keys.toSet());
    expect(adminEn.keys.toSet(), adminRu.keys.toSet());
    for (final map in [adminRu, adminKk, adminEn]) {
      expect(map.values.where((v) => v.trim().isEmpty), isEmpty);
    }
  });
}
