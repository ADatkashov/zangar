import 'package:flutter/widgets.dart';

import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/scope.dart';
import 'account_api.dart';
import 'http_account_api.dart';

/// The account API of the running app: the real HTTP backend, an honest "not connected" otherwise.
AccountApi accountApiOf(BuildContext context) {
  final api = CheckoutScope.of(context).api;
  if (api is HttpBackend) return HttpAccountApi.of(api);
  return api is AccountApi ? api as AccountApi : const NotConnectedAccountApi();
}
