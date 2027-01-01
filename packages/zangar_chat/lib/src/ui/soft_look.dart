import 'package:material_ui/material_ui.dart';

/// Opt-in V3.1 Client look of the chat (frames 127:104182, 127:104205, 171:306150, 127:103682). An app switches it
/// on by adding it to its theme together with the V3.1 `ZV31` extension; without it the chat looks as before.
@immutable
class ChatSoftLook extends ThemeExtension<ChatSoftLook> {
  const ChatSoftLook();

  static bool of(BuildContext context) => Theme.of(context).extension<ChatSoftLook>() != null;

  @override
  ChatSoftLook copyWith() => this;

  @override
  ChatSoftLook lerp(covariant ChatSoftLook? other, double t) => this;
}
