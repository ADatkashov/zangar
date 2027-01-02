import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'appointment.dart';
import 'core.dart';
import 'salon.dart';

/// Operator permissions of the Beauty service (`GET /control/me`). The server enforces every call.
abstract final class BeautyPerm {
  static const adminsManage = 'ADMINS_MANAGE';
  static const auditRead = 'AUDIT_READ';
  static const ordersRead = 'ORDERS_READ';
  static const catalogWrite = 'CATALOG_WRITE';
  static const analyticsRead = 'ANALYTICS_READ';
  static const clientsBlock = 'CLIENTS_BLOCK';
}

/// Operator roles of the Beauty registry (wire codes).
const beautyOperatorRoles = ['super_admin', 'support', 'finance', 'catalog', 'analyst'];

class BeautyOperatorMe {
  const BeautyOperatorMe(this.subject, this.role, this.permissions);
  final String subject;
  final String? role;
  final Set<String> permissions;

  static BeautyOperatorMe fromJson(Map<String, dynamic> j) => BeautyOperatorMe(j['subject'] as String, j['role'] as String?,
      {for (final p in j['permissions'] as List) p as String});
}

class BeautyPageOf<T> {
  const BeautyPageOf(this.total, this.items, this.hasNext);
  final int total;
  final List<T> items;
  final bool hasNext;

  static BeautyPageOf<T> fromJson<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) parse) => BeautyPageOf(
      j['total'] as int, [for (final i in j['items'] as List) parse(i as Map<String, dynamic>)], j['hasNext'] == true);
}

/// A salon row of the Control directory.
class ControlSalon {
  const ControlSalon({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    required this.timezone,
    required this.active,
    required this.suspended,
    required this.suspensionReason,
    required this.specialists,
    required this.services,
    required this.createdAt,
  });
  final String id;
  final String name;
  final String city;
  final String? address;
  final String timezone;
  final bool active;
  final bool suspended;
  final String? suspensionReason;
  final int specialists;
  final int services;
  final DateTime? createdAt;

  static ControlSalon fromJson(Map<String, dynamic> j) => ControlSalon(
        id: j['id'] as String,
        name: j['name'] as String,
        city: j['city'] as String,
        address: j['addressText'] as String?,
        timezone: j['timezone'] as String? ?? '',
        active: j['active'] == true,
        suspended: j['suspended'] == true,
        suspensionReason: j['suspensionReason'] as String?,
        specialists: j['specialists'] as int? ?? 0,
        services: j['services'] as int? ?? 0,
        createdAt: CityTime.tryParse(j['createdAt'] as String?),
      );
}

class ControlSpecialist {
  const ControlSpecialist(this.id, this.name, this.active, this.available, this.linked, this.suspended, this.reason);
  final String id;
  final String name;
  final bool active;
  final bool available;
  final bool linked;
  final bool suspended;
  final String? reason;

  static ControlSpecialist fromJson(Map<String, dynamic> j) => ControlSpecialist(j['id'] as String, j['name'] as String,
      j['active'] == true, j['available'] == true, j['linked'] == true, j['suspended'] == true,
      j['suspensionReason'] as String?);
}

class ControlServiceRow {
  const ControlServiceRow(this.id, this.title, this.categoryCode, this.priceFrom, this.price, this.minutes, this.active,
      this.suspended, this.reason);
  final String id;
  final String title;
  final String? categoryCode;
  final bool priceFrom;
  final int price;
  final int minutes;
  final bool active;
  final bool suspended;
  final String? reason;

  static ControlServiceRow fromJson(Map<String, dynamic> j) => ControlServiceRow(
      j['id'] as String,
      j['title'] as String,
      j['categoryCode'] as String?,
      j['priceType'] == 'from',
      j['priceFromTenge'] as int,
      j['durationMinutes'] as int,
      j['active'] == true,
      j['suspended'] == true,
      j['suspensionReason'] as String?);
}

class ControlSalonDetail {
  const ControlSalonDetail(this.salon, this.members, this.schedule, this.specialists, this.services, this.byStatus,
      this.ratingAverage, this.ratingCount);
  final ControlSalon salon;
  final int members;
  final List<WorkingDay> schedule;
  final List<ControlSpecialist> specialists;
  final List<ControlServiceRow> services;
  final Map<String, int> byStatus;
  final num? ratingAverage;
  final int ratingCount;

  int get appointments => byStatus.values.fold(0, (a, b) => a + b);

  static ControlSalonDetail fromJson(Map<String, dynamic> j) => ControlSalonDetail(
      ControlSalon.fromJson(j['partner'] as Map<String, dynamic>),
      j['memberCount'] as int,
      [for (final d in j['schedule'] as List) WorkingDay.fromJson(d as Map<String, dynamic>)],
      [for (final s in j['specialists'] as List) ControlSpecialist.fromJson(s as Map<String, dynamic>)],
      [for (final s in j['services'] as List) ControlServiceRow.fromJson(s as Map<String, dynamic>)],
      _counts(j['appointmentsByStatus']),
      j['ratingAverage'] as num?,
      j['ratingCount'] as int? ?? 0);
}

Map<String, int> _counts(Object? json) => {for (final e in (json as Map? ?? const {}).entries) '${e.key}': e.value as int};

class ControlSummary {
  const ControlSummary({
    required this.appointments,
    required this.byStatus,
    required this.confirmedPayments,
    required this.revenue,
    required this.salons,
    required this.suspendedSalons,
    required this.specialists,
    required this.suspendedSpecialists,
    required this.services,
    required this.suspendedServices,
    required this.unpublishedReviews,
  });
  final int appointments;
  final Map<String, int> byStatus;
  final int confirmedPayments;
  final int revenue;
  final int salons;
  final int suspendedSalons;
  final int specialists;
  final int suspendedSpecialists;
  final int services;
  final int suspendedServices;
  final int unpublishedReviews;

  static ControlSummary fromJson(Map<String, dynamic> j) => ControlSummary(
        appointments: j['appointmentsTotal'] as int,
        byStatus: _counts(j['appointmentsByStatus']),
        confirmedPayments: j['confirmedPayments'] as int,
        revenue: j['confirmedRevenueTenge'] as int,
        salons: j['partners'] as int,
        suspendedSalons: j['suspendedPartners'] as int,
        specialists: j['specialists'] as int,
        suspendedSpecialists: j['suspendedSpecialists'] as int,
        services: j['services'] as int,
        suspendedServices: j['suspendedServices'] as int,
        unpublishedReviews: j['unpublishedReviews'] as int,
      );
}

/// An appointment as the operator registry sees it: with its salon, without any client identity.
class ControlAppointment {
  const ControlAppointment(this.visit, this.salonId, this.salonName, this.city);
  final Appointment visit;
  final String salonId;
  final String salonName;
  final String city;

  static ControlAppointment fromJson(Map<String, dynamic> j) => ControlAppointment(
      Appointment.fromJson(j), j['partnerId'] as String, j['partnerName'] as String, j['city'] as String);
}

class ControlHistoryEntry {
  const ControlHistoryEntry(this.actorRole, this.action, this.fromStatus, this.toStatus, this.detail, this.at);
  final String actorRole;
  final String action;
  final String? fromStatus;
  final String toStatus;
  final String? detail;
  final DateTime at;

  static ControlHistoryEntry fromJson(Map<String, dynamic> j) => ControlHistoryEntry(j['actorRole'] as String,
      j['action'] as String, j['fromStatus'] as String?, j['toStatus'] as String, j['detail'] as String?,
      CityTime.parse(j['at'] as String));
}

class ControlAppointmentDetail {
  const ControlAppointmentDetail(this.appointment, this.history);
  final ControlAppointment appointment;
  final List<ControlHistoryEntry> history;

  static ControlAppointmentDetail fromJson(Map<String, dynamic> j) => ControlAppointmentDetail(
      ControlAppointment.fromJson(j['appointment'] as Map<String, dynamic>),
      [for (final h in j['history'] as List) ControlHistoryEntry.fromJson(h as Map<String, dynamic>)]);
}

class ControlReview {
  const ControlReview(this.id, this.salonName, this.appointmentNumber, this.review);
  final String id;
  final String salonName;
  final String appointmentNumber;
  final SalonReview review;

  static ControlReview fromJson(Map<String, dynamic> j) => ControlReview(
      j['id'] as String, j['partnerName'] as String, j['appointmentNumber'] as String, SalonReview.fromJson(j));
}

class ControlOperator {
  const ControlOperator(this.subject, this.name, this.role, this.active);
  final String subject;
  final String name;
  final String role;
  final bool active;

  static ControlOperator fromJson(Map<String, dynamic> j) => ControlOperator(
      j['subject'] as String, j['displayName'] as String, j['role'] as String, j['active'] == true);
}

class ControlOperators {
  const ControlOperators(this.page, this.bootstrap);
  final BeautyPageOf<ControlOperator> page;

  /// Super admins set by deployment configuration; they cannot be changed here.
  final List<String> bootstrap;
}

class ControlAuditEntry {
  const ControlAuditEntry(this.actorSubject, this.actorRole, this.action, this.targetType, this.targetId, this.reason, this.at);
  final String actorSubject;
  final String actorRole;
  final String action;
  final String targetType;
  final String targetId;
  final String? reason;
  final DateTime at;

  static ControlAuditEntry fromJson(Map<String, dynamic> j) => ControlAuditEntry(
      j['actorSubject'] as String,
      j['actorRole'] as String,
      j['action'] as String,
      j['targetType'] as String,
      j['targetId'] as String,
      j['reason'] as String?,
      CityTime.parse(j['createdAt'] as String));
}

/// One salon-local day of `GET /control/analytics`; money is what salons confirmed as received.
class BeautyDayFigures {
  const BeautyDayFigures(this.date, this.appointments, this.completed, this.cancelled, this.declined, this.noShow, this.received);
  final DateTime date;
  final int appointments;
  final int completed;
  final int cancelled;
  final int declined;
  final int noShow;
  final int received;

  static BeautyDayFigures fromJson(Map<String, dynamic> j) => BeautyDayFigures(
      DateTime.parse(j['date'] as String),
      j['appointments'] as int,
      j['completed'] as int,
      j['cancelled'] as int,
      j['declined'] as int,
      j['noShow'] as int,
      j['receivedTenge'] as int);
}

class BeautySalonFigures {
  const BeautySalonFigures(this.id, this.name, this.appointments, this.completed, this.received);
  final String id;
  final String name;
  final int appointments;
  final int completed;
  final int received;

  static BeautySalonFigures fromJson(Map<String, dynamic> j) => BeautySalonFigures(j['partnerId'] as String,
      j['name'] as String, j['appointments'] as int, j['completed'] as int, j['receivedTenge'] as int);
}

/// Platform figures of a period; clients are only counted, never identified.
class BeautyPlatformAnalytics {
  const BeautyPlatformAnalytics(this.uniqueClients, this.returningClients, this.days, this.topSalons);
  final int uniqueClients;
  final int returningClients;
  final List<BeautyDayFigures> days;
  final List<BeautySalonFigures> topSalons;

  static BeautyPlatformAnalytics fromJson(Map<String, dynamic> j) => BeautyPlatformAnalytics(
      j['uniqueClients'] as int, j['returningClients'] as int,
      [for (final d in j['days'] as List) BeautyDayFigures.fromJson(d as Map<String, dynamic>)],
      [for (final s in j['topSalons'] as List) BeautySalonFigures.fromJson(s as Map<String, dynamic>)]);
}

/// A client Control blocked in Beauty. Only the Keycloak subject is known: Beauty has no client directory.
class ControlClientBlock {
  const ControlClientBlock(this.subject, this.reason, this.blockedAt, this.blockedBy);
  final String subject;

  /// For operators only; `erased` after the account was erased.
  final String reason;
  final DateTime blockedAt;
  final String blockedBy;

  static ControlClientBlock fromJson(Map<String, dynamic> j) => ControlClientBlock(j['subject'] as String,
      j['reason'] as String, CityTime.parse(j['blockedAt'] as String), j['blockedBy'] as String);
}

/// What can be suspended and restored; the name is the path segment.
enum BeautyModerated { partners, specialists, services }

/// The operator side of the Beauty service (`/api/v1/control/*`).
class BeautyControlApi {
  BeautyControlApi({required String baseUrl, required BeautySend send, Duration timeout = const Duration(seconds: 100)})
      : _t = BeautyTransport(baseUrl: baseUrl, send: send, timeout: timeout);

  final BeautyTransport _t;

  Future<BeautyOperatorMe> me() async => BeautyOperatorMe.fromJson(await _t.object('GET', '/control/me'));

  Future<ControlSummary> summary({DateTime? from, DateTime? to}) async => ControlSummary.fromJson(
      await _t.object('GET', '/control/summary', query: {'from': _day(from), 'to': _day(to)}));

  Future<BeautyPlatformAnalytics> analytics({DateTime? from, DateTime? to, String? city}) async =>
      BeautyPlatformAnalytics.fromJson(
          await _t.object('GET', '/control/analytics', query: {'from': _day(from), 'to': _day(to), 'city': city}));

  Future<BeautyPageOf<ControlSalon>> salons(
          {String query = '', bool? suspended, String? city, int page = 0, int size = 20}) async =>
      BeautyPageOf.fromJson(
          await _t.object('GET', '/control/partners', query: {
            'query': query.isEmpty ? null : query,
            'suspended': suspended,
            'city': city,
            'page': page,
            'size': size,
          }),
          ControlSalon.fromJson);

  Future<ControlSalonDetail> salon(String id) async =>
      ControlSalonDetail.fromJson(await _t.object('GET', '/control/partners/$id'));

  /// Registers a salon; [memberSubject] is the Keycloak subject of the owner.
  Future<void> createSalon({
    required String name,
    required String city,
    required String memberSubject,
    String? address,
    num? latitude,
    num? longitude,
    String? timezone,
  }) async {
    await _t.object('POST', '/control/partners', body: {
      'name': name,
      'city': city,
      'addressText': address,
      'latitude': latitude,
      'longitude': longitude,
      'timezone': timezone,
      'memberSubject': memberSubject,
    });
  }

  /// A suspension needs a [reason]; the server refuses it without one.
  Future<void> suspend(BeautyModerated kind, String id, String reason) =>
      _t.call('POST', '/control/${kind.name}/$id/suspend', body: {'reason': reason});

  Future<void> restore(BeautyModerated kind, String id, {String? reason}) =>
      _t.call('POST', '/control/${kind.name}/$id/restore', body: {'reason': reason});

  Future<BeautyPageOf<ControlAppointment>> appointments(
          {String? salonId, String? status, DateTime? from, DateTime? to, int page = 0, int size = 20}) async =>
      BeautyPageOf.fromJson(
          await _t.object('GET', '/control/appointments', query: {
            'partnerId': salonId,
            'status': status,
            'from': _day(from),
            'to': _day(to),
            'page': page,
            'size': size,
          }),
          ControlAppointment.fromJson);

  Future<ControlAppointmentDetail> appointment(String id) async =>
      ControlAppointmentDetail.fromJson(await _t.object('GET', '/control/appointments/$id'));

  Future<BeautyPageOf<ControlReview>> reviews({bool? published, int page = 0, int size = 20}) async => BeautyPageOf.fromJson(
      await _t.object('GET', '/control/reviews', query: {'published': published, 'page': page, 'size': size}),
      ControlReview.fromJson);

  Future<void> setReviewPublished(String id, bool published) =>
      _t.call('PUT', '/control/reviews/$id/publication', body: {'published': published});

  /// Active categories (the service has no management endpoints for them).
  Future<List<Category>> categories(String lang) => _t.list('/catalog/categories', Category.fromJson, query: {'lang': lang});

  Future<ControlOperators> operators({int page = 0, int size = 20}) async {
    final j = await _t.object('GET', '/control/admins', query: {'page': page, 'size': size});
    return ControlOperators(BeautyPageOf.fromJson(j, ControlOperator.fromJson),
        [for (final s in j['bootstrapSubjects'] as List? ?? const []) s as String]);
  }

  Future<void> inviteOperator({required String subject, required String name, required String role}) =>
      _t.call('POST', '/control/admins', body: {'subject': subject, 'displayName': name, 'role': role});

  Future<void> changeOperatorRole(String subject, String role, {String? reason}) =>
      _t.call('PUT', '/control/admins/${Uri.encodeComponent(subject)}/role', body: {'role': role, 'reason': reason});

  Future<void> setOperatorActive(String subject, bool active, {String? reason}) => _t.call(
      'POST', '/control/admins/${Uri.encodeComponent(subject)}/${active ? 'activate' : 'deactivate'}',
      body: {'reason': reason});

  Future<BeautyPageOf<ControlAuditEntry>> auditLog(
          {String? targetType, String? targetId, int page = 0, int size = 20}) async =>
      BeautyPageOf.fromJson(
          await _t.object('GET', '/control/audit-log',
              query: {'targetType': targetType, 'targetId': targetId, 'page': page, 'size': size}),
          ControlAuditEntry.fromJson);

  Future<BeautyPageOf<ControlClientBlock>> blockedClients({int page = 0, int size = 20}) async => BeautyPageOf.fromJson(
      await _t.object('GET', '/control/clients/blocked', query: {'page': page, 'size': size}),
      ControlClientBlock.fromJson);

  /// Idempotent: for a client already blocked the server answers with the existing block and keeps its reason.
  Future<ControlClientBlock> blockClient(String subject, String reason) async => ControlClientBlock.fromJson(
      await _t.object('POST', '/control/clients/${Uri.encodeComponent(subject)}/block', body: {'reason': reason}));

  Future<void> unblockClient(String subject) =>
      _t.call('POST', '/control/clients/${Uri.encodeComponent(subject)}/unblock');

  static String? _day(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
