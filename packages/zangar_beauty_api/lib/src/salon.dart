import 'package:zangar_design/zangar_design.dart' show CityTime;

class Salon {
  const Salon(this.id, this.name, this.city, this.address, this.latitude, this.longitude, this.logoUrl, this.suspended);
  final String id;
  final String name;
  final String city;
  final String? address;
  final num? latitude;
  final num? longitude;
  final String? logoUrl;
  final bool suspended;

  static Salon fromJson(Map<String, dynamic> j) => Salon(j['id'] as String, j['name'] as String, j['city'] as String,
      j['addressText'] as String?, j['latitude'] as num?, j['longitude'] as num?, j['logoUrl'] as String?,
      j['suspended'] == true);
}

/// One working weekday, 1 = Monday; times are "HH:mm".
class WorkingDay {
  const WorkingDay(this.weekday, this.start, this.end);
  final int weekday;
  final String start;
  final String end;

  static WorkingDay fromJson(Map<String, dynamic> j) => WorkingDay(
      j['weekday'] as int, (j['startTime'] as String).substring(0, 5), (j['endTime'] as String).substring(0, 5));

  Map<String, Object> toJson() => {'weekday': weekday, 'startTime': start, 'endTime': end};
}

class Category {
  const Category(this.id, this.title, [this.code]);
  final String id;
  final String title;
  final String? code;

  static Category fromJson(Map<String, dynamic> j) =>
      Category(j['id'] as String, j['title'] as String, j['code'] as String?);
}

class SalonService {
  const SalonService(this.id, this.title, this.description, this.categoryId, this.priceFrom, this.price, this.minutes,
      this.buffer, this.active, this.suspended);
  final String id;
  final String title;
  final String? description;
  final String? categoryId;
  final bool priceFrom;
  final int price;
  final int minutes;
  final int buffer;
  final bool active;
  final bool suspended;

  static SalonService fromJson(Map<String, dynamic> j) => SalonService(
      j['id'] as String,
      j['title'] as String,
      j['description'] as String?,
      j['categoryId'] as String?,
      j['priceType'] == 'from',
      j['priceFromTenge'] as int,
      j['durationMinutes'] as int,
      j['bufferMinutes'] as int,
      j['active'] == true,
      j['suspended'] == true);
}

class Specialist {
  const Specialist(this.id, this.name, this.photoUrl, this.active, this.available, this.linked, this.inviteExpiresAt,
      this.restricted);
  final String id;
  final String name;
  final String? photoUrl;
  final bool active;
  final bool available;
  final bool linked;
  final DateTime? inviteExpiresAt;
  final bool restricted;

  bool get invited => !linked && inviteExpiresAt != null;

  static Specialist fromJson(Map<String, dynamic> j) => Specialist(
      j['id'] as String,
      j['name'] as String,
      j['photoUrl'] as String?,
      j['active'] == true,
      j['available'] == true,
      j['linked'] == true,
      CityTime.tryParse(j['inviteExpiresAt'] as String?),
      j['restricted'] == true);
}

class Invite {
  const Invite(this.code, this.expiresAt);
  final String code;
  final DateTime expiresAt;

  static Invite fromJson(Map<String, dynamic> j) => Invite(j['code'] as String, CityTime.parse(j['expiresAt'] as String));
}

class TimeOff {
  const TimeOff(this.id, this.from, this.to, this.reason);
  final String id;
  final DateTime from;
  final DateTime to;
  final String? reason;

  static TimeOff fromJson(Map<String, dynamic> j) => TimeOff(j['id'] as String, CityTime.parse(j['startsAt'] as String),
      CityTime.parse(j['endsAt'] as String), j['reason'] as String?);
}

class SalonReview {
  const SalonReview(this.rating, this.comment, this.serviceTitle, this.specialistName, this.published, this.createdAt,
      {this.specialistId});
  final String? specialistId;
  final int rating;
  final String? comment;
  final String serviceTitle;
  final String? specialistName;
  final bool published;
  final DateTime createdAt;

  static SalonReview fromJson(Map<String, dynamic> j) => SalonReview(j['rating'] as int, j['comment'] as String?,
      j['serviceTitle'] as String, j['specialistName'] as String?, j['published'] == true,
      CityTime.parse(j['createdAt'] as String),
      specialistId: j['specialistId'] as String?);
}

/// Where an image goes: the salon logo, a specialist's photo or a service gallery.
class ImageTarget {
  const ImageTarget.logo() : path = '/logo';
  const ImageTarget.specialist(String id) : path = '/specialists/$id/photo';
  const ImageTarget.gallery(String serviceId) : path = '/services/$serviceId/gallery';
  final String path;
}

/// [uploadUrl] is a credential: never log or store it.
class ImageTicket {
  const ImageTicket(this.uploadUrl, this.revision);
  final String uploadUrl;
  final String revision;

  static ImageTicket fromJson(Map<String, dynamic> j) => ImageTicket(j['uploadUrl'] as String, j['revision'] as String);
}

class GalleryImage {
  const GalleryImage(this.id, this.url, this.order, this.available);
  final String id;
  final String url;
  final int order;
  final bool available;

  static GalleryImage fromJson(Map<String, dynamic> j) =>
      GalleryImage(j['id'] as String, j['url'] as String, j['order'] as int? ?? 0, j['available'] != false);
}
