import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'appointment.dart';
import 'core.dart';
import 'salon.dart';

/// The signed-in specialist (`/pro/me`).
class ProProfile {
  const ProProfile({
    required this.id,
    required this.name,
    required this.partnerId,
    required this.partnerName,
    required this.city,
    required this.active,
    required this.available,
    required this.verified,
    required this.restricted,
  });

  final String id;
  final String name;
  final String partnerId;
  final String partnerName;
  final String city;
  final bool active;
  final bool available;
  final bool verified;
  final bool restricted;

  static ProProfile fromJson(Map<String, dynamic> j) => ProProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    partnerId: j['partnerId'] as String,
    partnerName: j['partnerName'] as String,
    city: j['city'] as String,
    active: j['active'] == true,
    available: j['available'] == true,
    verified: j['verified'] == true,
    restricted: j['restricted'] == true,
  );
}

/// The public card of the specialist's own salon: its address and weekly hours (the only schedule the API has).
class ProSalon {
  const ProSalon(this.address, this.hours);
  final String? address;

  /// Days the salon works; a weekday that is missing is a day off.
  final List<WorkingDay> hours;

  static ProSalon fromJson(Map<String, dynamic> j) => ProSalon(
    (j['salon'] as Map<String, dynamic>?)?['addressText'] as String?,
    [for (final d in j['workingHours'] as List? ?? const []) WorkingDay.fromJson(d as Map<String, dynamic>)],
  );
}

/// One event of the specialist's feed. No actor or client identity is carried.
class ProNotice {
  const ProNotice({
    required this.id,
    required this.appointmentId,
    required this.number,
    required this.serviceTitle,
    required this.action,
    required this.status,
    required this.at,
    required this.read,
  });

  final int id;
  final String appointmentId;
  final String number;
  final String serviceTitle;
  final String action;
  final String status;
  final DateTime at;
  final bool read;

  static ProNotice fromJson(Map<String, dynamic> j) => ProNotice(
    id: (j['id'] as num).toInt(),
    appointmentId: j['appointmentId'] as String,
    number: j['appointmentNumber'] as String,
    serviceTitle: j['serviceTitle'] as String,
    action: j['action'] as String,
    status: j['status'] as String,
    at: CityTime.parse(j['at'] as String),
    read: j['read'] == true,
  );
}

class ProFeed {
  const ProFeed(this.unread, this.items);
  final int unread;
  final List<ProNotice> items;

  static ProFeed fromJson(Map<String, dynamic> j) => ProFeed((j['unread'] as num).toInt(), [
    for (final i in j['items'] as List) ProNotice.fromJson(i as Map<String, dynamic>),
  ]);
}

/// Who the visit is for. The server names the client only on appointments assigned to the signed-in specialist, with
/// the phone already masked.
class ProClient {
  const ProClient(this.name, this.phoneMasked, {this.typedBySalon = false, this.salonEntry = false});
  final String? name;
  final String? phoneMasked;

  /// The contact was typed by the salon and nobody verified it (`clientContactSource: salon`).
  final bool typedBySalon;

  /// The salon entered the visit itself (`source: salon`).
  final bool salonEntry;

  /// Null when the answer carries none of these.
  static ProClient? fromJson(Map<String, dynamic> j) {
    final name = j['clientName'] as String?, phone = j['clientPhoneMasked'] as String?;
    final typed = j['clientContactSource'] == 'salon', entry = j['source'] == 'salon';
    if (name == null && phone == null && !entry) return null;
    return ProClient(name, phone, typedBySalon: typed, salonEntry: entry);
  }
}

/// A weekly interval of the specialist's own hours or breaks.
class ProInterval {
  const ProInterval(this.weekday, this.start, this.end);
  final int weekday;
  final String start;
  final String end;

  static ProInterval fromJson(Map<String, dynamic> j) => ProInterval(
    (j['weekday'] as num).toInt(),
    (j['startTime'] as String).substring(0, 5),
    (j['endTime'] as String).substring(0, 5),
  );
}

class ProTimeOff {
  const ProTimeOff(this.id, this.start, this.end, this.reason);
  final String id;
  final DateTime start;
  final DateTime end;
  final String? reason;

  static ProTimeOff fromJson(Map<String, dynamic> j) => ProTimeOff(
    j['id'] as String,
    CityTime.parse(j['startsAt'] as String),
    CityTime.parse(j['endsAt'] as String),
    j['reason'] as String?,
  );
}

/// The specialist's own schedule, edited by the salon (`GET /pro/schedule`). Empty [days] means the salon's hours.
class ProSchedule {
  const ProSchedule(this.days, this.breaks, this.timeOff);
  final List<ProInterval> days;
  final List<ProInterval> breaks;
  final List<ProTimeOff> timeOff;

  static ProSchedule fromJson(Map<String, dynamic> j) => ProSchedule(
    [for (final d in j['days'] as List) ProInterval.fromJson(d as Map<String, dynamic>)],
    [for (final d in j['breaks'] as List) ProInterval.fromJson(d as Map<String, dynamic>)],
    [for (final d in j['timeOff'] as List) ProTimeOff.fromJson(d as Map<String, dynamic>)],
  );
}

/// What a salon invitation code led to (`POST /pro/invite/accept`).
class ProInvitation {
  const ProInvitation(this.partnerName, this.roleGranted);
  final String partnerName;

  /// False while the sign-in does not yet carry the specialist role.
  final bool roleGranted;

  static ProInvitation fromJson(Map<String, dynamic> j) =>
      ProInvitation(j['partnerName'] as String, j['proRole'] == 'granted');
}

/// The specialist side of the Beauty service (`/api/v1/pro/*`).
class BeautyProApi {
  BeautyProApi({required String baseUrl, required BeautySend send, Duration timeout = const Duration(seconds: 100)})
    : _t = BeautyTransport(baseUrl: baseUrl, send: send, timeout: timeout);

  final BeautyTransport _t;

  Future<ProProfile> me() async => ProProfile.fromJson(await _t.object('GET', '/pro/me'));

  Future<void> setAvailable(bool available) => _t.call('PUT', '/pro/availability', body: {'available': available});

  final _clients = <String, ProClient>{};

  /// The client of a visit read before, when the server sent one.
  ProClient? clientOf(String appointmentId) => _clients[appointmentId];

  /// Drops the client data kept in memory (sign-out).
  void forgetClients() => _clients.clear();

  Appointment _visit(Map<String, dynamic> j) {
    final visit = Appointment.fromJson(j);
    final client = ProClient.fromJson(j);
    client == null ? _clients.remove(visit.id) : _clients[visit.id] = client;
    return visit;
  }

  /// How far back the default list reaches: the current and the previous month.
  static const historyDays = 62;
  static const _pageSize = 200;
  static const _maxPages = 10;

  /// The specialist's visits from [from] (by default [historyDays] ago) to [to] inclusive (by default no end), oldest
  /// first. Every page is read, so upcoming visits are never cut off by older ones.
  Future<List<Appointment>> appointments({DateTime? from, DateTime? to}) async {
    final now = CityTime.now();
    final start = from ?? DateTime(now.year, now.month, now.day - historyDays);
    final visits = <Appointment>[];
    var more = true;
    for (var page = 0; more && page < _maxPages; page++) {
      more = false;
      final result = await _t.call(
        'GET',
        '/pro/appointments',
        query: {'from': _date(start), 'to': to == null ? null : _date(to), 'page': page, 'size': _pageSize},
        onHeaders: (h) => more = h['x-has-next'] == 'true',
      );
      if (result is! List) throw const BeautyException('invalid_response');
      visits.addAll([for (final v in result) _visit(v as Map<String, dynamic>)]);
    }
    return visits;
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<ProSchedule> schedule() async => ProSchedule.fromJson(await _t.object('GET', '/pro/schedule'));

  Future<ProInvitation> acceptInvite(String code) async =>
      ProInvitation.fromJson(await _t.object('POST', '/pro/invite/accept', body: {'code': code}));

  Future<Appointment> appointment(String id) async => _visit(await _t.object('GET', '/pro/appointments/$id'));

  /// accept, decline, start or complete. There is no cancellation by the specialist.
  Future<Appointment> act(Appointment a, String action) async =>
      _visit(await _t.object('POST', '/pro/appointments/${a.id}/$action', query: {'expectedVersion': a.version}));

  Future<List<SalonReview>> reviews() => _t.list('/pro/reviews', SalonReview.fromJson);

  Future<ProFeed> notifications() async => ProFeed.fromJson(await _t.object('GET', '/pro/notifications'));

  Future<void> markNotificationsRead() => _t.call('POST', '/pro/notifications/read');

  Future<ProSalon> salon(String partnerId) async =>
      ProSalon.fromJson(await _t.object('GET', '/public/salons/$partnerId'));
}
