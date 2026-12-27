/// Topics the server publishes, plus [refresh], which the client raises itself when it cannot tell what was missed.
abstract final class RealtimeTopics {
  static const order = 'order';
  static const chat = 'chat';
  static const availability = 'availability';
  static const location = 'location';
  static const payment = 'payment';
  static const review = 'review';
  static const application = 'application';
  static const membership = 'membership';
  static const notification = 'notification';
  static const refresh = 'refresh';
  static const session = 'session';
}

/// "Something changed, re-read it." Carries identifiers only.
class RealtimeSignal {
  const RealtimeSignal({this.id, required this.topic, required this.action, this.bookingId, this.targetId});

  /// Re-read everything on screen: the gap could not be replayed, or the socket is down and this is a poll.
  const RealtimeSignal.refresh([String action = 'resync']) : this(topic: RealtimeTopics.refresh, action: action);

  final int? id;
  final String topic;
  final String action;
  final String? bookingId;
  final String? targetId;

  static RealtimeSignal? tryParse(Object? json) {
    if (json is! Map) return null;
    final topic = json['topic'], action = json['action'];
    if (topic is! String || action is! String) return null;
    final id = json['id'], booking = json['bookingId'], target = json['targetId'];
    return RealtimeSignal(
      id: id is int ? id : null,
      topic: topic,
      action: action,
      bookingId: booking is String ? booking : null,
      targetId: target is String ? target : null,
    );
  }
}
