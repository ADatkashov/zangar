import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system Android/iOS share sheet with [text]. Injected into the screen so tests can replace it.
typedef ShareText = Future<void> Function(String text, {String? subject});

Future<void> shareViaSystem(String text, {String? subject}) async {
  await SharePlus.instance.share(ShareParams(text: text, subject: subject));
}

/// The sheet used by the screen. Tests replace it; the app never does.
@visibleForTesting
ShareText shareImpl = shareViaSystem;
