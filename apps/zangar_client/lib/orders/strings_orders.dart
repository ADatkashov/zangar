import 'localization/list.dart';
import 'localization/direct_payments.dart';
import 'localization/payments.dart';
import 'localization/history.dart';
import 'localization/hub.dart';
import 'localization/changes.dart';
import 'localization/estimate.dart';
import 'localization/location.dart';
import 'localization/review.dart';

/// RU/KK/EN copy of "Мои заказы", the order history and the review. KK is written by the team and not yet reviewed by a native speaker.
/// Nothing here promises round-the-clock support or in-app payment: neither exists.
const ordersStrings = <String, Map<String, String>>{
  'ru': {...orderListRu, ...orderPaymentsRu, ...orderDirectPaymentsRu, ...orderHistoryRu, ...orderChangesRu, ...orderEstimateRu, ...orderReviewRu, ...orderLocationRu, ...orderHubRu},
  'kk': {...orderListKk, ...orderPaymentsKk, ...orderDirectPaymentsKk, ...orderHistoryKk, ...orderChangesKk, ...orderEstimateKk, ...orderReviewKk, ...orderLocationKk, ...orderHubKk},
  'en': {...orderListEn, ...orderPaymentsEn, ...orderDirectPaymentsEn, ...orderHistoryEn, ...orderChangesEn, ...orderEstimateEn, ...orderReviewEn, ...orderLocationEn, ...orderHubEn},
};
