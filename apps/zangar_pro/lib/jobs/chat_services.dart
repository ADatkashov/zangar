import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// The app's chat: the same authorized session as every other request, an encrypted offline copy per account.
ChatServices proChatServices({required String serviceUrl, required IdentitySession session, required SecureStore store}) {
  return ChatServices(
    api: HttpChatApi(baseUrl: serviceUrl, side: ChatSide.specialist, transport: session.send),
    cache: ChatCache(
      store: ChatStore(read: store.read, write: store.write, delete: store.delete),
      account: () {
        try {
          return session.userId;
        } on FormatException {
          return null; // not a readable token: nothing is cached
        }
      },
    ),
  );
}
