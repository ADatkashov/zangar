import 'dart:typed_data';

import '../booking/booking_transport.dart' show BookingApiException;
import '../booking/models.dart';

enum PhotoState { uploading, uploaded, failed }

/// One problem photo on the details step. Either picked now (has [bytes]) or restored from the draft (has [url]).
class PhotoItem {
  PhotoItem({required this.localId, this.bytes, this.contentType, this.serverId, this.url, this.state = PhotoState.uploading});
  final int localId;
  final Uint8List? bytes;
  final String? contentType;
  String? serverId;
  String? url;
  PhotoState state;
  double progress = 0;
}

enum LoadState { idle, loading, ready, failed }

enum PlaceState { none, resolving, found, notFound, failed }

/// [closed]: the direction takes no new orders.
enum SubmitState { idle, sending, failed, slotTaken, rejected, closed, blocked }

/// How a refused order shows: the direction is closed, the order itself is wrong, or the send failed.
SubmitState refusedSubmitState(BookingApiException e) {
  if (e.code == 'feature_disabled') return SubmitState.closed;
  if (e.code == 'account_blocked') return SubmitState.blocked;
  return const [400, 404, 409, 422].contains(e.status) ? SubmitState.rejected : SubmitState.failed;
}

/// What the user sees after the order was created.
class CheckoutResult {
  const CheckoutResult(this.request, {this.addressNote});
  final BookingRequest request;

  /// `coAddressNotSaved` / `coAddressLimit` when the "save address" choice could not be honoured; null otherwise.
  final String? addressNote;
}
