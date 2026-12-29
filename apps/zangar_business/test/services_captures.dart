import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';

import 'support/shot.dart';
import 'capture_fixtures.dart';

void registerServicesCaptures() {
  testWidgets('capture service published', skip: !shotsEnabled, (t) async {
    final svc = captureServicesApi();
    final offer = (await svc.list()).first;
    await captureScreen(t, 'service_published', ServicePublishedScreen(api: svc, offer: offer));
  });

  testWidgets('capture service categories', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'service_categories', ServiceCategoriesScreen(api: captureServicesApi()));
  });

  testWidgets('capture service details', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'service_details',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-profile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('open-services')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('service-s1')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture service edit', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'service_edit',
      HomeShell(api: captureOrdersApi(), services: captureServicesApi(), onSignOut: () {}),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-profile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('open-services')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('service-s1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('svc-details-edit')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture category detail', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'category_detail',
      ServiceCategoriesScreen(api: captureServicesApi()),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('category-c1')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture activate dialog', skip: !shotsEnabled, (t) async {
    const inactive = Specialist(id: 'sp9', name: 'Тимур С.', linked: true, active: false, specialtyRu: 'Сантехник');
    await captureScreen(
      t,
      'activate_dialog',
      EmployeeScreen(api: captureOrdersApi(), specialist: inactive),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-tab-actions')));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 120);
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('employee-toggle')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture service stats card', skip: !shotsEnabled, (t) async {
    final svc = captureServicesApi();
    final offer = (await svc.list()).first;
    await captureScreen(
      t,
      'service_stats_card',
      ServiceEditScreen(api: svc, existing: offer),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.byKey(const Key('service-stats')), 120, scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture service status', skip: !shotsEnabled, (t) async {
    final svc = captureServicesApi();
    final offer = (await svc.list()).first;
    await captureScreen(t, 'service_status', ServiceStatusScreen(api: svc, offer: offer, categoryName: 'Сантехника'));
  });

  for (var step = 0; step < 5; step++) {
    testWidgets('capture wizard step ${step + 1}', skip: !shotsEnabled, (t) async {
      Future<void> next() async {
        await t.tap(find.byKey(const Key('wiz-next')));
        await t.pumpAndSettle();
      }

      await captureScreen(
        t,
        'wiz_${step + 1}',
        ServiceWizardScreen(api: captureServicesApi()),
        settle: (t) async {
          await t.pumpAndSettle();
          if (step == 0) {
            await t.tap(find.byKey(const Key('wiz-category-c1')));
            await t.pumpAndSettle();
            return;
          }
          await t.tap(find.byKey(const Key('wiz-category-c1')));
          await t.pumpAndSettle();
          await next();
          await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
          await t.enterText(
            find.byKey(const Key('svc-summary')),
            'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.',
          );
          await t.enterText(find.byKey(const Key('svc-master')), 'Ерлан');
          if (step == 1) {
            await t.pumpAndSettle();
            return;
          }
          await next();
          await t.enterText(find.byKey(const Key('svc-price')), '8000');
          if (step == 2) {
            await t.pumpAndSettle();
            return;
          }
          await next();
          if (step == 3) return;
          await next();
        },
      );
    });
  }
}
