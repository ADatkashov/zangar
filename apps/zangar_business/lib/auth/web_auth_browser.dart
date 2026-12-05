import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:zangar_identity/zangar_identity.dart';

typedef AuthenticateFn = Future<String> Function({required String url, required String callbackUrlScheme});

Future<String> _defaultAuthenticate({required String url, required String callbackUrlScheme}) =>
    FlutterWebAuth2.authenticate(url: url, callbackUrlScheme: callbackUrlScheme);

/// [AuthBrowser] for the SDK: opens the SYSTEM browser (Chrome Custom Tabs on Android) via flutter_web_auth_2. Never a WebView.
/// The SDK builds the authorization URL (PKCE S256, state, nonce) and validates the callback; this adapter only transports.
class WebAuthBrowser implements AuthBrowser {
  WebAuthBrowser({AuthenticateFn? authenticate}) : _authenticate = authenticate ?? _defaultAuthenticate;

  final AuthenticateFn _authenticate;

  @override
  Future<Uri?> authorize(Uri authorizationUrl, String callbackScheme) async {
    try {
      final callback = await _authenticate(url: authorizationUrl.toString(), callbackUrlScheme: callbackScheme);
      return Uri.parse(callback);
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return null; // user closed the browser: the SDK turns null into LoginCancelledException
      rethrow;
    }
  }
}
