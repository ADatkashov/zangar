import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system Android/iOS share sheet with [text]. Injected into the screen so tests can replace it.
typedef ShareText = Future<void> Function(String text, {String? subject});

Future<void> shareViaSystem(String text, {String? subject, Rect? origin}) async {
  await SharePlus.instance.share(ShareParams(text: text, subject: subject, sharePositionOrigin: origin));
}

/// The sheet used by the screen. Tests replace it; the app never does.
ShareText shareImpl = shareViaSystem;

Future<void> shareFrom(BuildContext context, ShareText? injected, String text, String title) async {
  final share = injected ?? shareImpl;
  if (share != shareViaSystem) return share(text, subject: title);
  final box = context.findRenderObject();
  final origin = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  await shareViaSystem(text, subject: title, origin: origin);
}
