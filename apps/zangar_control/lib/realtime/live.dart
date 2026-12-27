import 'package:zangar_realtime/zangar_realtime.dart';

/// Which signals make each group of screens read again. Signals carry identifiers only, so every screen re-reads
/// through its own authorized call (ADR-021).
abstract final class LiveTopics {
  static const orders = {RealtimeTopics.order, RealtimeTopics.payment};
  static const orderDetail = {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.chat};
  static const orderChat = {RealtimeTopics.order, RealtimeTopics.chat};
  static const location = {RealtimeTopics.location, RealtimeTopics.order};
  static const disputes = {RealtimeTopics.chat, RealtimeTopics.order};
  static const disputeCase = {RealtimeTopics.chat, RealtimeTopics.order, RealtimeTopics.payment};
  static const support = {RealtimeTopics.chat};
  static const finance = {RealtimeTopics.payment, RealtimeTopics.order};
  static const reviews = {RealtimeTopics.review};
  static const applications = {RealtimeTopics.application};
  static const business = {RealtimeTopics.application, RealtimeTopics.membership, RealtimeTopics.availability};
  static const specialists = {RealtimeTopics.availability, RealtimeTopics.order, RealtimeTopics.membership};
  static const performance = {RealtimeTopics.order, RealtimeTopics.review};
  static const client = {RealtimeTopics.order, RealtimeTopics.review, RealtimeTopics.chat};
  static const everything = {
    RealtimeTopics.order,
    RealtimeTopics.chat,
    RealtimeTopics.payment,
    RealtimeTopics.review,
    RealtimeTopics.application,
    RealtimeTopics.membership,
    RealtimeTopics.availability,
  };
}

/// A background read: [apply] runs only when it succeeded, so a failed one keeps what the screen shows. A screen
/// built on a `FutureBuilder` stores `SynchronousFuture(value)`, which swaps in without a spinner.
Future<void> silently<T>(Future<T> Function() load, void Function(T value) apply) async {
  final T value;
  try {
    value = await load();
  } on Object {
    return;
  }
  apply(value);
}
