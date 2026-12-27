import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/shell/control_section.dart';

void main() {
  test('all 14 sections have unique keys and labels', () {
    expect(ControlSection.values, hasLength(15));
    expect(ControlSection.values.map((s) => s.key).toSet(), hasLength(15));
    expect(ControlSection.values.map((s) => s.labelKey).toSet(), hasLength(15));
  });

  test(
    'mobile order and restricted menu entries follow independent capabilities',
    () {
      for (final orders in [false, true]) {
        for (final catalog in [false, true]) {
          for (final admins in [false, true]) {
            bool visible(ControlSection s) => s.isVisible(
              hasOrders: orders,
              hasCatalog: catalog,
              showAdmins: admins,
            );
            expect(
              ControlSection.primaryMobile.where(visible).map((s) => s.key),
              [
                'tab-overview',
                'tab-business',
                if (orders) 'tab-orders',
                'tab-disputes-support',
              ],
            );
            expect(visible(ControlSection.clients), catalog);
            expect(visible(ControlSection.catalog), catalog);
            expect(visible(ControlSection.admins), admins);
          }
        }
      }
    },
  );
}
