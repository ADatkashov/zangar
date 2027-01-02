/// Lifecycle, options and analytics models of an own offer (`Service`, `Addon`,
/// `ServiceAnalytics` in the Home Services contract). Everything here is read from
/// or written to the server; nothing is derived locally.
library;

/// Where the specialist works (`serviceType`).
enum ServiceType {
  home,
  office,
  both;

  static ServiceType parse(Object? v) => switch (v) {
    'office' => ServiceType.office,
    'both' => ServiceType.both,
    _ => ServiceType.home,
  };
}

/// A paid add-on option of an offer (`Addon`).
class ServiceAddon {
  const ServiceAddon({required this.title, required this.price});
  final String title;
  final int price;

  static ServiceAddon fromJson(Map<String, dynamic> j) => ServiceAddon(title: j['title'] as String, price: (j['price'] as num).toInt());
  Map<String, Object?> toJson() => {'title': title.trim(), 'price': price};
}

/// One day of the analytics series (`date` is a plain `yyyy-MM-dd`).
class ServiceDailyPoint {
  const ServiceDailyPoint({required this.date, required this.views, required this.orders});
  final String date;
  final int views;
  final int orders;
}

/// Real counters of one own service for a 7/30/90-day window (`ServiceAnalytics`).
/// Views are customer detail opens recorded by the API; revenue is the sum of the
/// price snapshots of completed requests created in the period. There is no
/// previous-period comparison, click-through or per-order list in the contract.
class ServiceAnalytics {
  const ServiceAnalytics({
    required this.serviceId,
    required this.days,
    required this.views,
    required this.orders,
    required this.completed,
    required this.cancelled,
    required this.declined,
    required this.revenueTenge,
    required this.daily,
  });
  final String serviceId;
  final int days;
  final int views;
  final int orders;
  final int completed;
  final int cancelled;
  final int declined;
  /// Null when the role may not see money.
  final int? revenueTenge;
  final List<ServiceDailyPoint> daily;

  static ServiceAnalytics fromJson(Map<String, dynamic> j) => ServiceAnalytics(
    serviceId: j['serviceId'] as String,
    days: (j['days'] as num).toInt(),
    views: (j['views'] as num).toInt(),
    orders: (j['orders'] as num).toInt(),
    completed: (j['completed'] as num).toInt(),
    cancelled: (j['cancelled'] as num).toInt(),
    declined: (j['declined'] as num).toInt(),
    revenueTenge: (j['revenueTenge'] as num?)?.toInt(),
    daily: [
      for (final d in (j['daily'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>())
        ServiceDailyPoint(date: d['date'] as String, views: (d['views'] as num).toInt(), orders: (d['orders'] as num).toInt()),
    ],
  );
}
