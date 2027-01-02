import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/shell/control_section.dart';

void main() {
  test('all sections have unique keys and labels', () {
    expect(ControlSection.values, hasLength(26));
    expect(ControlSection.values.map((s) => s.key).toSet(), hasLength(26));
    expect(ControlSection.values.map((s) => s.labelKey).toSet(), hasLength(26));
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
              hasCompanyQueue: orders,
            );
            expect(
              ControlSection.primaryMobile.where(visible).map((s) => s.key),
              [
                'tab-overview',
                if (orders) 'tab-problems',
                if (orders) 'tab-orders',
                // Search covers the client directory too.
                if (orders || catalog) 'tab-search',
              ],
            );
            expect(visible(ControlSection.clients), catalog);
            expect(visible(ControlSection.catalog), catalog);
            expect(visible(ControlSection.admins), admins);
            // Fails closed: hidden unless the caller proves the operator may see it.
            expect(visible(ControlSection.infrastructure), isFalse);
            expect(visible(ControlSection.securityTrust), isFalse);
            expect(visible(ControlSection.restrictions), isFalse);
          }
        }
      }
    },
  );
}
