import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatPrice, formatTime, weekdayShort;

String statusLabelOf(Strings s, String status) => s[switch (status) {
      'pending' => 'beStPending',
      'confirmed' => 'beStConfirmed',
      'assigned' => 'beStAssigned',
      'accepted' => 'beStAccepted',
      'in_progress' => 'beStInProgress',
      'completed' => 'beStCompleted',
      'cancelled' => 'beStCancelled',
      'declined' => 'beStDeclined',
      'no_show' => 'beStNoShow',
      _ => 'beStUnknown',
    }];

String noticeText(Strings s, BeautyEvent n) => s[switch (n.action) {
      'create' => 'beNoticePending',
      'confirm' => 'beNoticeConfirmed',
      'cancel' => 'beNoticeCancelled',
      'decline' => n.status == 'declined' ? 'beNoticeDeclined' : 'beNoticeGeneric',
      'assign' => 'beNoticeAssigned',
      'accept' => 'beNoticeAccepted',
      'start' => 'beNoticeStarted',
      'complete' => 'beNoticeCompleted',
      'reschedule' => 'beNoticeRescheduled',
      'no_show' => 'beNoticeNoShow',
      'price_propose' => 'beNoticePriceProposed',
      'price_accept' => 'beNoticePriceAccepted',
      'price_decline' => 'beNoticePriceDeclined',
      final a when a.startsWith('payment') => 'beNoticePayment',
      _ => 'beNoticeGeneric',
    }];

String priceText(Strings s, int tenge, {required bool from}) => from ? s['beFrom'].replaceAll('{p}', formatPrice(tenge)) : formatPrice(tenge);

/// A booked "from" price stays a minimum until an amount is agreed or the visit is over.
bool showsFrom(Appointment a) => a.priceFrom && a.agreedPrice == null && a.status != 'completed';

String minutesText(Strings s, int minutes) => s['beMin'].replaceAll('{n}', '$minutes');

/// "Вс, 27 дек, 14:00".
String visitTimeText(Strings s, DateTime at) =>
    '${weekdayShort(s.lang, at)}, ${formatDay(s.lang, DateTime(at.year, at.month, at.day))}, ${formatTime(at)}';

String errorText(Strings s, BeautyException e) => s[e.offline
    ? 'beOffline'
    : switch (e.code) {
        'too_early' => 'beTooEarly',
        'cancel_window_closed' => 'beWindowClosed',
        'booking_limit_reached' => 'beBookingLimit',
        'feature_disabled' => 'beDisabled',
        'rate_limited' => 'beRateLimited',
        'account_blocked' => 'accountBlocked',
        'slot_taken' => 'beSlotTaken',
        'consumer_time_conflict' => 'beTimeConflict',
        'specialist_not_available' || 'specialist_not_found' => 'beMasterBusy',
        'invalid_slot' => 'beInvalidSlot',
        'visit_too_long' => 'beVisitTooLong',
        'stale_version' => 'beStale',
        'price_changed' => 'beFpChanged',
        'invite_invalid' => 'beInviteBad',
        'invite_rate_limited' => 'beInviteLimited',
        'already_linked' => 'beInviteLinked',
        'promo_not_found' || 'promo_wrong_partner' => 'bePromoNotFound',
        'promo_inactive' || 'promo_not_started' => 'bePromoInactive',
        'promo_expired' => 'bePromoExpired',
        'promo_not_first_order' => 'bePromoFirstOnly',
        'promo_not_repeat_order' => 'bePromoRepeatOnly',
        'promo_limit_reached' || 'promo_budget_exhausted' => 'bePromoUsedUp',
        'promo_user_limit_reached' => 'bePromoUsed',
        'promo_min_order' => 'bePromoMinOrder',
        'promo_price_not_fixed' => 'bePromoFromPrice',
        'promo_rate_limited' => 'bePromoLimited',
        'promo_already_applied' => 'bePromoOther',
        'promo_order_paid' || 'promo_payment_pending' || 'promo_order_closed' => 'bePromoLocked',
        _ => 'beActionFailed',
      }];
