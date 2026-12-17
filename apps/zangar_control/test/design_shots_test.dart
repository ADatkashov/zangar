import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_control/disputes/models.dart' show Dispute, DisputeStatus, ThreadMessage;
import 'package:zangar_control/orders/orders_api.dart' show ControlEstimate, ControlEstimateLine;
import 'package:zangar_control/reviews/reviews_api.dart' show ControlReview;
import 'package:zangar_control/support/support_api.dart' show SupportRequest;
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/support_queue_screen.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'marketing_test.dart' show FakeBanners;
import 'reviews_test.dart' show FakeReviews;
import 'onboarding_test.dart' show FakePartners;
import 'company_history_test.dart' show CompanyOrdersFixture;
import 'performance_test.dart' show PerformanceFixture;
import 'orders_test.dart' show FakeOrders;
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Visual captures of the Control shell against design/home-services/control
/// (canvas sizes from the source PNGs). Opt-in: skipped unless ZANGAR_SHOTS,
/// ZANGAR_FONTS and ZANGAR_DESIGN_FONTS are set (see test/support/shot.dart).
Widget _shell({bool performance = false, bool history = false}) => ControlShell(
      api: FakeApi([dispute()]),
      partners: performance || history ? PerformanceFixture() : FakePartners(),
      support: FakeSupport(),
      catalog: FakeCatalog(),
      orders: history ? CompanyOrdersFixture() : (FakeOrders()..extra.add(FakeOrders.orderWithPoint)),
      banners: FakeBanners(),
      reviews: FakeReviews()
        ..items = [
          const ControlReview(
            id: 'r1',
            bookingId: 'o2',
            orderNumber: 'Z-100501',
            serviceTitle: 'Электрик',
            partnerName: 'Мастер ТОО',
            rating: 5,
            comment: 'Качественно и быстро',
            punctual: true,
            quality: true,
            tidy: false,
            published: false,
            createdAt: '2026-12-14T10:00:00Z',
          ),
        ],
      accountSecurity: FakeAccountSecurity(),
      settings: AppSettings(),
      onSignOut: () {},
    );

Future<void> Function(WidgetTester) _go(String key) => (WidgetTester t) async {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    };

const _tall = Size(1487, 1058);

void main() {
  for (final entry in const {
    'specialist-performance': ['tab-specialists', 'specialist-sp1', 'sp-performance'],
    'company-performance': ['tab-business', 'company-p1', 'biz-performance'],
    'company-history': ['tab-business', 'company-p1', 'biz-orders'],
    'company-accrual': ['tab-business', 'company-p1', 'biz-accrual'],
    'payout-details': ['tab-finance', 'fin-tab-payouts', 'payout-p1'],
    'payment-details': ['tab-finance', 'payment-pay-1'],
    'payment-refunds': ['tab-finance', 'fin-seg-refunds'],
    'payment-export': ['tab-finance', 'fin-export'],
    'company-profile': ['tab-business', 'company-p1'],
    'specialist-history-all': ['tab-specialists', 'specialist-sp2', 'sp-open-history', 'history-completed-false'],
    'specialist-history': ['tab-specialists', 'specialist-sp2', 'sp-open-history'],
    'specialist-detail': ['tab-specialists', 'specialist-sp2'],
    'analytics-business': ['tab-analytics', 'ana-tab-business'],
    'analytics-specialists': ['tab-analytics', 'ana-tab-specialists'],
    'analytics-services': ['tab-analytics', 'ana-tab-services'],
    'analytics-finance': ['tab-analytics', 'ana-tab-finance'],
    'reviews': ['tab-reviews'],
    'reviews-pending': ['tab-reviews', 'reviews-filter-pending'],
    'admins': ['tab-admins'],
    'shell-order-detail': ['tab-orders', 'order-o1'],
    'shell-dispute-detail': ['tab-disputes-support', 'dispute-d1'],
    'audit-problems': ['tab-orders', 'seg-problems'],
    'audit-events': ['tab-orders', 'order-o1', 'tab-statuses'],
    'audit-assignee': ['tab-orders', 'order-o1', 'tab-specialist'],
    'audit-photos': ['tab-orders', 'order-o1', 'tab-photos'],
    'audit-add-category': ['tab-catalog', 'cat-seg-categories', 'category-add'],
    'audit-edit-category': ['tab-catalog', 'cat-seg-categories', 'category-c1'],
    'audit-service': ['tab-catalog', 'service-s1'],
    'audit-featured': ['tab-catalog', 'service-featured-s1'],
    'audit-banner': ['tab-marketing', 'mkt-create'],
    'audit-city': ['tab-geography', 'geo-city-almaty'],
    'categories': ['tab-catalog', 'cat-seg-categories'],
  }.entries) {
    testWidgets('capture ${entry.key}', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ctrl-${entry.key}-light', _shell(performance: entry.key.endsWith('performance') || entry.key == 'specialist-detail', history: entry.key == 'company-profile' || entry.key == 'company-history' || entry.key == 'company-accrual'),
          logical: entry.key.startsWith('specialist-') ? _tall : const Size(1672, 941),
          settle: (t) async {
        for (final key in entry.value) {
          await t.ensureVisible(find.byKey(Key(key)));
          await t.pumpAndSettle();
          await _go(key)(t);
        }
      });
    });
  }

  testWidgets('capture overview', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-light', _shell(), logical: _tall);
  });

  testWidgets('capture overview month', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-month', _shell(), logical: _tall, settle: _go('period-month'));
  });

  testWidgets('capture overview dark', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-dark', _shell(), logical: _tall, mode: ThemeMode.dark);
  });

  testWidgets('capture orders', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-orders-light', _shell(), logical: _tall, settle: _go('tab-orders'));
  });

  testWidgets('capture finance', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-finance-light', _shell(), settle: _go('tab-finance'));
  });

  testWidgets('capture disputes', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-disputes-light', _shell(), settle: _go('tab-disputes-support'));
  });

  testWidgets('capture business', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-business-light', _shell(), settle: _go('tab-business'));
  });

  testWidgets('capture catalog', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-catalog-light', _shell(), settle: _go('tab-catalog'));
  });

  for (final key in ['set-city-almaty', 'set-system-card']) {
    testWidgets('capture audit-$key', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ctrl-audit-$key-light', _shell(), logical: _tall, settle: (t) async {
        await _go('tab-settings')(t);
        final target = find.byKey(Key(key));
        await t.scrollUntilVisible(target, 120,
            scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
        await Scrollable.ensureVisible(t.element(target), alignment: 0.35);
        await t.pumpAndSettle();
      });
    });
  }

  testWidgets('capture settings', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-settings-light', _shell(), logical: const Size(1671, 941), settle: (WidgetTester t) async {
      await _go('tab-settings')(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('set-security-card')),
        120,
        scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first,
      );
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture specialists', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-specialists-light', _shell(), logical: _tall, settle: _go('tab-specialists'));
  });

  testWidgets('capture orders map', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-orders-map-light', _shell(), logical: _tall, settle: (WidgetTester t) async {
      await _go('tab-orders')(t);
      await t.tap(find.byKey(const Key('ord-view-map')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    });
  });

  testWidgets('capture order payment', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-order-payment-light', _shell(), settle: (WidgetTester t) async {
      await _go('tab-orders')(t);
      await t.tap(find.byKey(const Key('order-o2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.ensureVisible(find.byKey(const Key('tab-payment')));
      await t.pump();
      await t.tap(find.byKey(const Key('tab-payment')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    });
  });

  testWidgets('capture catalog cities', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-catalog-cities-light', _shell(), settle: (WidgetTester t) async {
      await _go('tab-catalog')(t);
      await t.tap(find.byKey(const Key('cat-seg-cities')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture finance payouts', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-finance-payouts-light', _shell(), settle: (WidgetTester t) async {
      await _go('tab-finance')(t);
      await t.tap(find.byKey(const Key('fin-tab-payouts')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture analytics', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-analytics-light', _shell(), settle: _go('tab-analytics'));
  });

  testWidgets('capture analytics clients', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-analytics-clients-light', _shell(), settle: (WidgetTester t) async {
      await _go('tab-analytics')(t);
      await t.tap(find.byKey(const Key('ana-tab-clients')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture marketing', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-marketing-light', _shell(), settle: _go('tab-marketing'));
  });

  testWidgets('capture geography', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-geography-light', _shell(), settle: _go('tab-geography'));
  });

  testWidgets('capture review detail', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-review-detail-light', _shell(), settle: (WidgetTester t) async {
      await _go('tab-reviews')(t);
      await t.tap(find.byKey(const Key('review-r1')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('capture clients', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-clients-light', _shell(), logical: _tall, settle: _go('tab-clients'));
  });

  testWidgets('capture order detail', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-order-detail-light',
      OrderDetailScreen(order: FakeOrders.order, api: FakeOrders()),
      logical: _tall,
    );
  });

  testWidgets('capture order estimate', skip: !shotsEnabled, (t) async {
    final api = FakeOrders()
      ..estimatesData = [
        ControlEstimate(
          id: 'e1',
          kind: 'estimate',
          title: 'Смеситель и работа',
          amountTenge: 18000,
          status: 'approved',
          createdAt: DateTime(2026, 12, 12, 13),
          decidedAt: DateTime(2026, 12, 12, 13, 42),
          lines: [
            ControlEstimateLine(id: 'l1', kind: 'service', title: 'Демонтаж старого смесителя', qty: 1, unit: 'шт', unitPriceTenge: 3000, lineTotalTenge: 3000),
            ControlEstimateLine(id: 'l2', kind: 'service', title: 'Установка нового смесителя', qty: 1, unit: 'шт', unitPriceTenge: 7000, lineTotalTenge: 7000),
            ControlEstimateLine(id: 'l3', kind: 'material', title: 'Смеситель', qty: 1, unit: 'шт', unitPriceTenge: 8000, lineTotalTenge: 8000),
          ],
        ),
        ControlEstimate(
          id: 'e2',
          kind: 'extra',
          title: 'Дополнительные работы',
          amountTenge: 6000,
          status: 'approved',
          createdAt: DateTime(2026, 12, 12, 14),
          decidedAt: DateTime(2026, 12, 12, 14, 5),
          lines: [
            ControlEstimateLine(id: 'l4', kind: 'service', title: 'Замена гибкой подводки (комплект)', qty: 1, unit: 'шт', unitPriceTenge: 4500, lineTotalTenge: 4500),
            ControlEstimateLine(id: 'l5', kind: 'service', title: 'Герметизация соединений', qty: 1, unit: 'шт', unitPriceTenge: 1500, lineTotalTenge: 1500),
          ],
        ),
      ];
    await captureScreen(
      t,
      'ctrl-order-estimate-light',
      OrderDetailScreen(order: FakeOrders.order, api: api),
      settle: (t) async {
        await t.tap(find.byKey(const Key('tab-estimate')));
        await t.pumpAndSettle();
      },
      logical: const Size(1536, 1024),
    );
  });

  testWidgets('capture dispute detail', skip: !shotsEnabled, (t) async {
    final api = FakeApi([])
      ..thread = [
        ThreadMessage(id: 'm1', authorRole: 'consumer', body: 'После ремонта кран продолжает протекать. Прошу устранить проблему или вернуть оплату.', createdAt: DateTime(2026, 12, 11, 16, 50)),
        ThreadMessage(id: 'm2', authorRole: 'pro', body: 'Исполнитель не согласен, считает работу выполненной', createdAt: DateTime(2026, 12, 11, 17, 20)),
      ];
    final dispute = Dispute(
      id: 'd-100284',
      bookingId: 'b-100546',
      reason: 'quality',
      description: 'Клиент утверждает, что услуга выполнена некачественно: после ремонта протекает кран.',
      status: DisputeStatus.open,
      createdAt: DateTime(2026, 12, 11, 16, 47),
      orderNumber: 'Z-100546',
      serviceTitle: 'Установка смесителя',
      partnerName: 'ИП «МастерДом»',
      specialistName: 'Тулешов Нурлан',
      priceType: 'fixed',
      priceFrom: 24000,
      currency: 'KZT',
      slot: DateTime(2026, 12, 11, 15, 30),
      completedAt: DateTime(2026, 12, 11, 15, 30),
    );
    await captureScreen(
      t,
      'ctrl-dispute-detail-light',
      DisputeScreen(dispute: dispute, api: api),
    );
  });

  testWidgets('capture support queue', skip: !shotsEnabled, (t) async {
    final api = FakeSupport([
      SupportRequest(
        id: 's1',
        category: 'order',
        message: 'Мастер не приехал на заказ',
        createdAt: DateTime(2026, 12, 14, 11, 24),
        bookingId: 'b1',
        orderNumber: 'Z-100531',
        serviceTitle: 'Установка кондиционера',
        partnerName: 'МастерДом',
        specialistName: 'Руслан К.',
        slot: DateTime(2026, 12, 14, 10),
      ),
      SupportRequest(id: 's2', category: 'payment', message: 'Не получается оплатить заказ', createdAt: DateTime(2026, 12, 14, 10, 5), status: 'answered', repliedAt: DateTime(2026, 12, 14, 12, 30)),
    ]);
    await captureScreen(t, 'ctrl-support-light', SupportQueueScreen(api: api));
  });

  testWidgets('capture support ticket', skip: !shotsEnabled, (t) async {
    final api = FakeSupport()
      ..thread = [
        ThreadMessage(id: 'm1', authorRole: 'consumer', body: 'Здравствуйте! Мастер не приехал на согласованное время (сегодня, 10:00). Заказ Z-100531. Подскажите, что делать?', createdAt: DateTime(2026, 12, 14, 11, 24)),
        ThreadMessage(id: 'm2', authorRole: 'control', body: 'Здравствуйте! Проверяем информацию по вашему заказу. Уточним у мастера причину задержки и вернёмся в ближайшее время.', createdAt: DateTime(2026, 12, 14, 11, 37)),
      ];
    final request = SupportRequest(
      id: 'sup-104827',
      category: 'order',
      message: 'Мастер не приехал на заказ',
      createdAt: DateTime(2026, 12, 14, 11, 24),
      bookingId: 'b1',
      orderNumber: 'Z-100531',
      serviceTitle: 'Установка кондиционера',
      partnerName: 'ИП «МастерДом»',
      specialistName: 'Руслан К.',
      slot: DateTime(2026, 12, 14, 10),
    );
    await captureScreen(
      t,
      'ctrl-support-ticket-light',
      SupportReplyScreen(request: request, api: api),
    );
  });

  testWidgets('capture access denied', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-access-denied-light',
      AccessDeniedScreen(onHome: () {}, onSettings: () {}),
      logical: _tall,
    );
  });

  testWidgets('capture overview kk', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-kk', _shell(), logical: _tall, locale: const Locale('kk'));
  });
}
