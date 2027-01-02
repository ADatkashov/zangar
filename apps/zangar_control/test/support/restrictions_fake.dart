import 'package:zangar_control/restrictions/restrictions_api.dart';

/// Records calls; answers with what the server would for the fixtures below.
class FakeRestrictions implements RestrictionsApi {
  FakeRestrictions([List<Restriction>? items]) : items = items ?? sample();

  List<Restriction> items;
  Object? error;
  final calls = <String>[];

  static List<Restriction> sample() => [
    Restriction(
      id: 'r1',
      subjectType: 'client',
      subjectId: 'c-1',
      subjectName: 'Айгерим',
      reason: 'Повторные неявки по трём заказам',
      partyNote: 'Три заказа подряд не состоялись',
      source: 'operator',
      createdAt: DateTime.utc(2026, 12, 20, 8),
      expiresAt: DateTime.utc(2027, 1, 20, 8),
      appeal: RestrictionAppeal(message: 'Мастер сам отменил два из них', status: 'pending', createdAt: DateTime.utc(2026, 12, 21)),
    ),
    Restriction(id: 'r2', subjectType: 'specialist', subjectId: 's-1', subjectName: 'Ерлан', source: 'legacy', createdAt: DateTime.utc(2026, 12, 1)),
  ];

  @override
  Future<({int total, List<Restriction> items})> list({
    String? subjectType,
    String? subjectId,
    String state = 'active',
    bool pendingAppeal = false,
    int limit = 20,
    int offset = 0,
  }) async {
    calls.add('list:${subjectType ?? ''}:${subjectId ?? ''}:$state:$pendingAppeal:$limit:$offset');
    if (error != null) throw error!;
    final found = [
      for (final r in items)
        if ((subjectType == null || r.subjectType == subjectType) &&
            (subjectId == null || r.subjectId == subjectId) &&
            (!pendingAppeal || r.appealPending))
          r,
    ];
    return (total: found.length, items: found.skip(offset).take(limit).toList());
  }

  @override
  Future<void> decide(String id, {required bool accept, required String reason}) async {
    calls.add('decide:$id:$accept:$reason');
    if (error != null) throw error!;
  }

  @override
  Future<void> lift(Restriction restriction, {required String reason}) async {
    calls.add('lift:${restriction.id}:$reason');
  }
}
