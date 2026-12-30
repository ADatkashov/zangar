import 'package:flutter/foundation.dart';

/// The app a device belongs to; the backend binds a token to exactly one app and one subject.
enum PushApp {
  client,
  business,
  pro,
  control;

  String get wire => name;
}

/// Android channel created at startup. The backend targets the same id (`FcmProvider.CHANNEL_ID`).
const pushChannelId = 'zangar_main';

/// Per-category channels the backend targets (`PushTemplates.Category`). A build that lacks one falls back to [pushChannelId].
const pushChannelOrders = 'zangar_orders';
const pushChannelReminders = 'zangar_reminders';
const pushChannelSupport = 'zangar_support';

/// Marketing has its own channel, so it can be muted in the phone settings without muting orders.
const pushChannelMarketing = 'zangar_marketing';
const pushChannelIds = {pushChannelOrders, pushChannelReminders, pushChannelSupport, pushChannelMarketing};

/// `PushMessage.domain` of a marketing message: tapping it opens the app, not an order or the notification feed.
const marketingPushDomain = 'marketing';

/// What the backend puts in the FCM `data` map: ids only, never names, addresses or prices.
@immutable
class PushMessage {
  const PushMessage({required this.eventId, required this.action, this.domain, this.app, this.bookingId, this.targetId, this.campaignId, this.title, this.body, this.channel});

  /// Stable per business event; the dedupe key.
  final String eventId;
  final String action;
  final String? domain;
  final String? app;
  final String? bookingId;
  final String? targetId;

  /// The marketing campaign of a message whose [domain] is [marketingPushDomain], to attribute an open to it.
  final String? campaignId;

  /// Server-localized text from the FCM notification block (used for the foreground local notification only).
  final String? title;
  final String? body;

  /// Android channel the server chose for the category (orders, reminders, support); used for the foreground notification too.
  final String? channel;

  /// Null when the payload carries no event id: such a message cannot be deduplicated or routed and is ignored.
  static PushMessage? fromData(Map<String, dynamic> data, {String? title, String? body, String? channel}) {
    final eventId = data['eventId']?.toString();
    final action = data['action']?.toString();
    if (eventId == null || eventId.isEmpty || action == null || action.isEmpty) return null;
    return PushMessage(
      eventId: eventId,
      action: action,
      domain: data['domain']?.toString(),
      app: data['app']?.toString(),
      bookingId: data['bookingId']?.toString(),
      targetId: data['targetId']?.toString(),
      campaignId: data['campaignId']?.toString(),
      title: title,
      body: body,
      channel: channel,
    );
  }

  Map<String, String> toData() => {
        'eventId': eventId,
        'action': action,
        'domain': ?domain,
        'app': ?app,
        'bookingId': ?bookingId,
        'targetId': ?targetId,
        'campaignId': ?campaignId,
      };
}

/// The user's notification settings, stored on the backend per account and app (so they survive sign-out and a new phone).
@immutable
class PushPreferences {
  const PushPreferences({this.push = true, this.hideDetails = false, this.orders = true, this.reminders = true, this.support = true});

  final bool push;
  final bool hideDetails;
  final bool orders;
  final bool reminders;
  final bool support;

  factory PushPreferences.fromJson(Map<String, dynamic> j) => PushPreferences(
        push: j['pushEnabled'] != false,
        hideDetails: j['hideDetails'] == true,
        orders: j['ordersEnabled'] != false,
        reminders: j['remindersEnabled'] != false,
        support: j['supportEnabled'] != false,
      );

  PushPreferences copyWith({bool? push, bool? hideDetails, bool? orders, bool? reminders, bool? support}) => PushPreferences(
        push: push ?? this.push,
        hideDetails: hideDetails ?? this.hideDetails,
        orders: orders ?? this.orders,
        reminders: reminders ?? this.reminders,
        support: support ?? this.support,
      );

  @override
  bool operator ==(Object other) =>
      other is PushPreferences &&
      other.push == push &&
      other.hideDetails == hideDetails &&
      other.orders == orders &&
      other.reminders == reminders &&
      other.support == support;

  @override
  int get hashCode => Object.hash(push, hideDetails, orders, reminders, support);
}
