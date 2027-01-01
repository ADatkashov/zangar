import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/shell/shell_layout.dart';
import 'package:zangar_control/ui/queue_screen.dart';

import 'dispute_unfinished_test.dart' show UnfinishedCases;
import 'support/shot.dart';
import 'ui_test.dart' show FakeApi;

/// Captures of the dispute on an unfinished order (Figma 9417:740259) on the console's content area (1440 less the
/// sidebar and the top bar) and on a phone.
const _desk = Size(1184, 1176);
const _phone = Size(390, 844);

class _Queue extends UnfinishedCases {
  @override
  Object? get decideError => _refuse ? const ControlApiException(409, 'invalid_state') : null;

  @override
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  }) async => (
    total: 1,
    counts: (open: 1, resolved: 13, rejected: 3, cancelled: 1),
    items: <DisputeCaseRow>[
      (
        id: 'd1',
        bookingId: 'b1',
        orderNumber: 'Z-101069',
        serviceTitle: 'Замена смесителя',
        partnerName: 'СанТехПро',
        specialistName: 'Ерлан С.',
        reason: 'price',
        status: 'open',
        descriptionPreview: 'Мастер предложил 12 000 ₸',
        createdAt: DateTime(2026, 12, 28, 18, 52),
        resolvedAt: null,
        ageHours: 48,
        messages: 2,
        photos: 0,
        priceType: 'from',
        priceFrom: 12000,
        currency: 'KZT',
      ),
    ],
  );
}

var _refuse = false;

Widget _queue() {
  final api = FakeApi([])
    ..thread = [
      ThreadMessage(
        id: 'm1',
        authorRole: 'consumer',
        body: 'С новой суммой не согласен, прошу разобраться.',
        createdAt: DateTime(2026, 12, 28, 18, 55),
      ),
      ThreadMessage(
        id: 'm2',
        authorRole: 'pro',
        body: 'Пришлось менять гибкую подводку. Готовы согласиться на 9 500 ₸.',
        createdAt: DateTime(2026, 12, 29, 10, 25),
      ),
    ];
  return ShellTitle(
    child: Scaffold(
      body: QueueScreen(api: api, cases: _Queue()),
    ),
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f.last);
  await t.pumpAndSettle();
  await t.tap(f.last);
  await t.pumpAndSettle();
}

Future<void> _fill(WidgetTester t, String action, [String? amount]) async {
  await _tap(t, action);
  await t.enterText(find.byKey(const Key('resolution')), 'Подводку согласовали в чате заказа');
  if (amount != null) await t.enterText(find.byKey(const Key('decide-amount')), amount);
  await t.pumpAndSettle();
}

void main() {
  final shots = <String, (Size, Future<void> Function(WidgetTester)?)>{
    'open': (_desk, null),
    'missing_action': (
      _desk,
      (t) async {
        await t.enterText(find.byKey(const Key('resolution')), 'Подводку согласовали в чате заказа');
        await _tap(t, 'decide');
      },
    ),
    'amount_error': (
      _desk,
      (t) async {
        await _fill(t, 'action-complete', '0');
        await _tap(t, 'decide');
      },
    ),
    'amount_filled': (_desk, (t) async => _fill(t, 'action-complete', '9 500')),
    'confirm_complete': (
      const Size(1184, 836),
      (t) async {
        await _fill(t, 'action-complete', '9 500');
        await _tap(t, 'decide');
      },
    ),
    'decided_complete': (
      _desk,
      (t) async {
        await _fill(t, 'action-complete', '9 500');
        await _tap(t, 'decide');
        await _tap(t, 'decide-confirm');
      },
    ),
    'confirm_cancel': (
      const Size(1184, 836),
      (t) async {
        await _fill(t, 'action-cancel');
        await _tap(t, 'decide');
      },
    ),
    'decided_rejected': (
      _desk,
      (t) async {
        await _fill(t, 'outcome-rejected');
        await _tap(t, 'decide');
        await _tap(t, 'decide-confirm');
      },
    ),
    'conflict': (
      const Size(1184, 836),
      (t) async {
        _refuse = true;
        await _fill(t, 'action-cancel');
        await _tap(t, 'decide');
        await _tap(t, 'decide-confirm');
      },
    ),
    'phone_detail': (const Size(390, 2000), (t) async => _tap(t, 'dispute-d1')),
    'phone': (_phone, null),
  };
  for (final entry in shots.entries) {
    final (size, act) = entry.value;
    for (final mode in [ThemeMode.light, if (entry.key == 'open') ThemeMode.dark]) {
      final name = '${entry.key}${mode == ThemeMode.dark ? '_dark' : ''}';
      testWidgets('v31 a1 capture $name', skip: !shotsEnabled, (t) async {
        _refuse = false;
        await captureScreen(
          t,
          name,
          _queue(),
          logical: size,
          mode: mode,
          settle: (t) async {
            await t.pumpAndSettle();
            if (act != null) await act(t);
          },
        );
      });
    }
  }
}
