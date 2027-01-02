import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'order_fixtures.dart';
import 'service_fixtures.dart';
import 'support/shot.dart';

/// Home Services screens of Business for the Design V2 comparison (opt-in, see support/shot.dart).
class _Member implements MembershipProbe {
  @override
  Future<MembershipResult> check() async => const MembershipResult(Membership.member);
}

class _Memory implements WorkspaceStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

void main() {
  final now = CityTime.now();
  DateTime at(int days, int hour) => DateTime(now.year, now.month, now.day + days, hour);
  FakeApi api() => FakeApi([
        order(OrderStatus.pending, id: 'n1', title: 'Установка смесителя', number: 'HS-1024', slot: at(0, 18)),
        order(OrderStatus.confirmed, id: 'n2', title: 'Замена розетки', number: 'HS-1025', slot: at(0, 19)),
        order(OrderStatus.inProgress, id: 'n3', sp: 'sp1', title: 'Генеральная уборка', number: 'HS-1026', slot: at(0, 14)),
        order(OrderStatus.completed, id: 'n4', sp: 'sp1', title: 'Чистка кондиционера', number: 'HS-1023', slot: at(0, 9)),
      ])..feedbackData = OrderFeedback(review: OrderReview(rating: 5, comment: 'Всё отлично, спасибо за работу!', createdAt: at(-1, 12)));
  final screens = <String, List<String>>{
    'dashboard': [],
    'orders': ['tab-queue'],
    'calendar': ['tab-calendar'],
    'team': ['tab-team'],
    'profile': ['tab-profile'],
    'catalog': ['tab-profile', 'open-services'],
    'reviews': ['tab-profile', 'open-reviews'],
    'disputes': ['tab-profile', 'open-disputes'],
    'notifications': ['tab-notifications'],
  };
  for (final MapEntry(key: name, value: taps) in screens.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('capture $name ${mode.name}', skip: !shotsEnabled, (t) async {
        final domains = WorkspaceController(store: _Memory(), modules: [
          for (final d in WorkspaceDomain.values) WorkspaceModule(domain: d, probe: _Member(), builder: (_) => const SizedBox()),
        ]);
        await domains.load();
        await captureScreen(
          t,
          '$name--${mode.name}',
          WorkspaceScope(
            controller: domains,
            child: HomeShell(api: api(), services: FakeServices(), onSignOut: () {}, settings: AppSettings()),
          ),
          logical: const Size(390, 844),
          mode: mode,
          settle: (t) async {
            await t.pumpAndSettle();
            for (final key in taps) {
              await t.ensureVisible(find.byKey(Key(key)));
              await t.pumpAndSettle();
              await t.tap(find.byKey(Key(key)));
              await t.pumpAndSettle();
            }
          },
        );
      });
    }
  }
}
