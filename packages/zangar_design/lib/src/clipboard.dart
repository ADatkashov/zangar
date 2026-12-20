import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// User-initiated copy with a visible confirmation, shared by all ZANGAR apps.
///
/// Only call this from an explicit user tap, with text the user can already see on screen (order number, address, promo code,
/// public link, permitted contact data). Never copy tokens, one-time codes, passwords or other secrets: [copy] refuses
/// empty text and anything shaped like a JWT as a last line of defence, but that is a guard, not permission.
///
/// The confirmation is always shown as a snackbar. Android 13+ also shows its own clipboard preview; Flutter cannot tell the
/// OS version without an extra plugin, so a brief duplicate there is accepted.
abstract final class ZClipboard {
  /// True when [text] looks like a JWT / bearer token (three base64url segments, header starting `eyJ`).
  static bool looksLikeToken(String text) => RegExp(r'^eyJ[\w-]+\.[\w-]+\.[\w-]+$').hasMatch(text.trim());

  /// Copies [text] and shows [message]. Returns whether anything was copied.
  static Future<bool> copy(BuildContext context, String text, {required String message}) async {
    final value = text.trim();
    if (value.isEmpty || looksLikeToken(value)) return false;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: value));
    messenger?.showSnackBar(SnackBar(content: Text(message)));
    return true;
  }
}
