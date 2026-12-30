/// One account of the company (`GET /partner/members`). The contract carries no name or phone: [id] is the account id and
/// [specialistId] the linked specialist, if any.
typedef PartnerMember = ({String id, String role, DateTime joinedAt, String? specialistId});

abstract interface class MembersApi {
  /// The signed-in account's own member id, or null when the host cannot tell.
  String? get selfId;

  Future<List<PartnerMember>> members();

  /// Ends the member's access (`DELETE /partner/members/{id}`); the server enforces the role, self-removal and last-owner rules.
  Future<void> removeMember(String id);
}
