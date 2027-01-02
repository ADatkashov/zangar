/// JSON helpers shared by the security models.
library;

typedef Json = Map<String, dynamic>;
typedef TrustPage<T> = ({int total, List<T> items});

List<Json> jsonList(Object? v) => (v as List).cast<Json>();
DateTime jsonTime(Object? v) => DateTime.parse(v as String);

TrustPage<T> parseTrustPage<T>(Json j, T Function(Json) item) =>
    (total: j['total'] as int, items: [for (final r in jsonList(j['items'])) item(r)]);
