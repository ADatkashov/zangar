import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_business/ui/service_details_screen.dart';
import 'package:zangar_business/ui/service_photos.dart';
import 'package:zangar_business/ui/service_stats_screen.dart';

import 'package:zangar_business/services/services_api.dart';

import 'service_fixtures.dart';
import 'support/shot.dart';
import 'capture_fixtures.dart';

void registerServicesCaptures() {
  _registerV31Captures();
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

final _v31Png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=');

FakeServices _v31Services() {
  OfferService row(String id, String title, int price, int slot, {String moderation = 'approved', bool active = true, bool archived = false, String category = 'c1'}) => OfferService(
    id: id,
    title: title,
    summary: 'Демонтаж старого и установка нового смесителя.',
    priceFrom: price,
    masterName: 'Ерлан',
    included: const ['Монтаж', 'проверка протечек'],
    workStart: '09:00',
    workEnd: '19:00',
    slotMinutes: slot,
    active: active,
    archived: archived,
    moderationState: moderation,
    categoryId: category,
  );
  return _V31Services([
    row('s1', 'Замена смесителя', 8000, 60),
    row('s2', 'Установка розетки', 5000, 30, category: 'c2'),
    row('s3', 'Чистка кондиционера', 12000, 90, moderation: 'pending', category: 'c3'),
    row('s4', 'Прочистка труб', 7000, 60, active: false),
    row('s5', 'Сборка шкафа', 9000, 90, archived: true, active: false, category: 'c3'),
  ])
    ..galleryData = const [
      GalleryImage(id: 'g1', order: 0, available: true),
      GalleryImage(id: 'g2', order: 1, available: true),
      GalleryImage(id: 'g3', order: 2, available: true),
    ]
    ..analyticsData = ServiceAnalytics(
      serviceId: 's1',
      days: 30,
      views: 126,
      orders: 9,
      completed: 7,
      cancelled: 1,
      declined: 1,
      revenueTenge: 56000,
      daily: [for (final (i, v) in [12, 18, 9, 22, 17, 25, 23].indexed) ServiceDailyPoint(date: '2026-12-${24 + i}', views: v, orders: 1)],
    );
}

class _V31Services extends FakeServices {
  _V31Services(super.items) {
    cityList = const [CityOption('almaty', 'Алматы'), CityOption('astana', 'Астана')];
    companyCity = 'almaty';
  }
  @override
  Future<List<ServiceCategory>> categories() async => [
    for (final (i, n) in const ['Сантехника', 'Электрика', 'Климат', 'Уборка', 'Сборка мебели', 'Ремонт'].indexed)
      ServiceCategory(id: 'c${i + 1}', titleRu: n, titleKk: n, titleEn: n),
  ];
}

Future<void> _tapKey(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void _registerV31Captures() {
  const phone = Size(390, 844);
  void shot(String name, Widget Function(FakeServices) screen, {Future<void> Function(WidgetTester)? then, FakeServices Function()? api}) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      final svc = (api ?? _v31Services)();
      await captureScreen(t, name, screen(svc), logical: phone, settle: (t) async {
        await t.pumpAndSettle();
        await then?.call(t);
        await t.pumpAndSettle();
      });
    });
  }

  shot('bz090', (a) => ServicesScreen(api: a));
  shot('bz091', (a) => ServiceDetailsScreen(api: a, offer: a.items.first));
  Future<void> wizard(WidgetTester t, int step) async {
    Future<void> unfocus() async {
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
    }

    await _tapKey(t, 'wiz-category-c1');
    if (step == 1) return;
    await _tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Демонтаж и установка');
    await t.enterText(find.byKey(const Key('svc-included')), 'Монтаж, проверка протечек');
    await _tapKey(t, 'svc-addon-add');
    await t.enterText(find.byKey(const Key('svc-addon-title')), 'Гибкая подводка');
    await t.enterText(find.byKey(const Key('svc-addon-price')), '750');
    await _tapKey(t, 'svc-addon-confirm');
    await t.scrollUntilVisible(find.byKey(const Key('svc-master')), 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.byKey(const Key('svc-master')), 'Ерлан');
    await unfocus();
    if (step == 2) {
      await t.drag(find.byType(ListView).first, const Offset(0, 2000));
      return;
    }
    await _tapKey(t, 'wiz-next');
    await t.enterText(find.byKey(const Key('svc-price')), '8000');
    await t.enterText(find.byKey(const Key('svc-end')), '19:00');
    await unfocus();
    if (step == 3) return;
    await _tapKey(t, 'wiz-next');
    await _tapKey(t, 'wiz-photo-add');
    await _tapKey(t, 'wiz-photo-add');
    if (step == 4) return;
    await _tapKey(t, 'wiz-next');
  }

  for (var step = 1; step <= 5; step++) {
    shot('bz${(91 + step).toString().padLeft(3, '0')}', (a) => ServiceWizardScreen(api: a, photoPicker: FakePhotoPicker(_v31Png)), then: (t) => wizard(t, step));
  }
  shot('bz097', (a) => ServicePublishedScreen(api: a, offer: a.items[2]));
  shot('bz098', (a) => ServiceFormScreen(api: a, existing: a.items.first));
  shot('bz099', (a) => ServiceStatusScreen(api: a, offer: a.items.first, categoryName: 'Сантехника'));
  shot('bz100', (a) => ServiceDetailsScreen(api: a, offer: a.items.first), then: (t) => _tapKey(t, 'svc-details-toggle'));
  shot('bz101', (a) => ServicesScreen(api: a), then: (t) => _tapKey(t, 'svc-filter-archive'));
  shot('bz102', (a) => ServiceStatsScreen(api: a, offer: a.items.first, categoryName: 'Сантехника'));
  shot('bz103', (a) => ServiceCategoriesScreen(api: a));
  shot('bz104', (a) => ServiceCategoriesScreen(api: a), then: (t) => _tapKey(t, 'category-c1'));
  shot('bz105', (a) => ServicePhotosScreen(api: a, serviceId: 's1'), then: (t) async {
    await t.tap(find.byTooltip('Удалить').first);
  });
  shot('bz107', (a) => ServiceWizardScreen(api: a), api: () => _v31Services()..companyCity = null, then: (t) async {
    await wizard(t, 3);
    await _tapKey(t, 'svc-city');
    await t.tap(find.text('Алматы'));
  });
  shot('bz106', (a) => ServiceWizardScreen(api: a), api: () => _v31Services()..companyCity = null, then: (t) => wizard(t, 3));
}
