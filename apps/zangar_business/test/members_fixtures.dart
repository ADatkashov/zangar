import 'dart:async';

import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/members_api.dart';

import 'order_fixtures.dart' show FakeApi, erlan;

const ownerPermissions = PartnerPermissions('OWNER', {'MEMBERS_MANAGE', 'MEMBERS_INVITE_LOW'});

/// Server stand-in for the member list and removal.
class FakeMembersApi extends FakeApi implements MembersApi {
  FakeMembersApi() : super([], team: [erlan]);

  final accounts = <PartnerMember>[
    (id: 'owner-1', role: 'OWNER', joinedAt: DateTime(2026, 9, 1), specialistId: null),
    (id: 'manager-1', role: 'MANAGER', joinedAt: DateTime(2026, 10, 3), specialistId: null),
    (id: 'staff-1', role: 'STAFF', joinedAt: DateTime(2026, 11, 12), specialistId: 'sp1'),
  ];
  final removed = <String>[];
  int loads = 0;
  Object? loadError;
  Object? removeError;
  Completer<void>? removalGate;

  @override
  String? get selfId => 'owner-1';

  @override
  Future<List<PartnerMember>> members() async {
    loads++;
    if (loadError != null) throw loadError!;
    return [...accounts];
  }

  @override
  Future<void> removeMember(String id) async {
    removed.add(id);
    await removalGate?.future;
    if (removeError != null) throw removeError!;
    accounts.removeWhere((m) => m.id == id);
  }
}
