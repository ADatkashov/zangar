import '../api/chat_api.dart';

/// Tells the server how far the other side's messages got: delivered once fetched, read only while on the screen.
/// Markers only move forward; a failed attempt is repeated after the next read of the thread.
class ChatReceipts {
  ChatReceipts(this.api, this.bookingId);

  final ChatApi api;
  final String bookingId;
  int _delivered = 0;
  int _read = 0;

  /// The server's own record of what this person has read.
  void known(int myReadSeq) {
    if (myReadSeq > _read) _read = myReadSeq;
    if (myReadSeq > _delivered) _delivered = myReadSeq;
  }

  /// [seq]: the newest message of the other side on this phone.
  Future<void> report(int seq, {required bool visible}) async {
    final delivered = seq > _delivered ? seq : null;
    final read = visible && seq > _read ? seq : null;
    if (delivered == null && read == null) return;
    final previousDelivered = _delivered;
    final previousRead = _read;
    if (delivered != null) _delivered = delivered;
    if (read != null) _read = read;
    try {
      await api.receipts(bookingId, delivered: delivered, read: read);
    } on Object {
      _delivered = previousDelivered;
      _read = previousRead;
    }
  }
}
