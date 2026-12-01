/// Opens the SYSTEM browser (ASWebAuthenticationSession / Chrome Custom Tabs, e.g. via flutter_appauth) and returns the
/// callback URI the identity provider redirected to. Never an embedded WebView.
abstract interface class AuthBrowser {
  /// Returns the full callback URI, or null when the user cancelled.
  Future<Uri?> authorize(Uri authorizationUrl, String callbackScheme);
}
