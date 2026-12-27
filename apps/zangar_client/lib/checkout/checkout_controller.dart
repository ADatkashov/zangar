import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/repository.dart';
import '../shell/address_book.dart';
import 'checkout_api.dart';
import 'location.dart';
import 'photo_io.dart';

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

enum SubmitState { idle, sending, failed, slotTaken, rejected }

/// What the user sees after the order was created.
class CheckoutResult {
  const CheckoutResult(this.request, {this.addressNote});
  final BookingRequest request;

  /// `coAddressNotSaved` / `coAddressLimit` when the "save address" choice could not be honoured; null otherwise.
  final String? addressNote;
}

const maxDescription = 500;
const maxPhotos = 5;

/// All state of one checkout (details, address, confirmation). Held by the first step and shared with the next ones, so going back and
/// forward keeps everything. Nothing here creates an order except [submit]; the unfinished checkout is also kept on the server so it
/// survives an app restart.
class CheckoutController extends ChangeNotifier {
  CheckoutController({
    required this.offer,
    required this.catalog,
    required this.booking,
    required this.api,
    required this.picker,
    required this.uploader,
    required this.location,
    required this.addresses,
    required this.now,
    required this.lang,
    this.draftDelay = const Duration(milliseconds: 800),
    this.geoDelay = const Duration(milliseconds: 600),
  });

  final ServiceOffer offer;
  final ServiceCatalog catalog;
  final BookingApi booking;
  final CheckoutApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;
  final LocationSource location;
  final AddressBook addresses;
  final DateTime Function() now;
  final String lang;
  final Duration draftDelay;
  final Duration geoDelay;

  bool _disposed = false;

  // ---- identity of the attempt ---------------------------------------------------------------------------------------
  String _checkoutId = _newId();
  String _addressId = AddressBook.newId();
  static String _newId() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
  }

  // ---- restore ---------------------------------------------------------------------------------------------------------
  LoadState restore = LoadState.idle;

  // ---- date and time ---------------------------------------------------------------------------------------------------
  late DateTime day = _today();
  DateTime? slot;
  LoadState slotsState = LoadState.idle;
  List<TimeSlot> slots = const [];
  int _slotToken = 0;

  /// The wall clock of the service city, in the offset the server states; the phone's own zone does not matter.
  DateTime cityNow() {
    final u = CityTime.fromInstant(now());
    return DateTime(u.year, u.month, u.day, u.hour, u.minute);
  }

  DateTime _today() {
    final n = cityNow();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime get today => _today();

  // ---- details ---------------------------------------------------------------------------------------------------------
  String description = '';
  bool urgent = false;
  bool materialsNeeded = false;
  final List<PhotoItem> photos = [];
  int _photoSeq = 0;
  final List<String> _pendingDeletes = [];

  /// A one-shot message key for the screen (snackbar), cleared when read.
  String? notice;
  String? takeNotice() {
    final n = notice;
    notice = null;
    return n;
  }

  /// `coDescription…` error shown under the field after a failed "Далее".
  bool showErrors = false;

  // ---- address ---------------------------------------------------------------------------------------------------------
  GeoCity? city;
  LoadState cityState = LoadState.idle;
  String street = '';
  String apartment = '';
  String entrance = '';
  String floor = '';
  String addressComment = '';
  double? latitude;
  double? longitude;
  PlaceState place = PlaceState.none;
  bool saveAddress = false;
  bool locating = false;
  Timer? _geoTimer;
  int _geoToken = 0;

  bool get hasPoint => latitude != null && longitude != null;

  /// The user's saved address that is the same as the typed one (so "save" would only duplicate it).
  SavedAddress? get alreadySaved {
    final s = street.trim().toLowerCase();
    if (s.isEmpty) return null;
    for (final a in addresses.items) {
      if (a.street.trim().toLowerCase() == s && a.apartment.trim().toLowerCase() == apartment.trim().toLowerCase()) return a;
    }
    return null;
  }

  // ---- submit ----------------------------------------------------------------------------------------------------------
  SubmitState submitState = SubmitState.idle;
  CheckoutResult? result;
  bool _submitting = false;

  // ======================================================================================================================
  // start: city, saved draft
  // ======================================================================================================================

  Future<void> start() async {
    restore = LoadState.loading;
    _loadCity();
    notifyListeners();
    try {
      final d = await api.loadDraft(offer.id);
      if (_disposed) return;
      if (d != null) await _apply(d);
      restore = LoadState.ready;
    } on Object {
      restore = LoadState.failed; // offline: the user can still start a new checkout; sending will say so
    }
    if (_disposed) return;
    loadSlots();
    notifyListeners();
  }

  Future<void> _loadCity() async {
    final c = offer.city;
    if (c == null) {
      cityState = LoadState.failed;
      return;
    }
    cityState = LoadState.loading;
    try {
      city = await api.cityBounds(c);
      cityState = LoadState.ready;
    } on Object {
      cityState = LoadState.failed;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> retryCity() async {
    await _loadCity();
  }

  Future<void> _apply(Map<String, Object?> d) async {
    String text(String k) => d[k] is String ? d[k] as String : '';
    description = text('description');
    if (description.length > maxDescription) description = description.substring(0, maxDescription);
    urgent = d['urgent'] == true;
    materialsNeeded = d['materialsNeeded'] == true;
    street = text('street');
    apartment = text('apartment');
    entrance = text('entrance');
    floor = text('floor');
    addressComment = text('addressComment');
    final lat = d['latitude'], lon = d['longitude'];
    if (lat is num && lon is num) {
      latitude = lat.toDouble();
      longitude = lon.toDouble();
      place = PlaceState.found;
    }
    final cid = text('checkoutId');
    if (cid.isNotEmpty) _checkoutId = cid;
    final aid = text('addressId');
    if (aid.isNotEmpty) _addressId = aid;
    saveAddress = d['saveAddress'] == true;
    final dayRaw = DateTime.tryParse(text('day'));
    final slotRaw = DateTime.tryParse(text('slot'));
    if (dayRaw != null && !DateTime(dayRaw.year, dayRaw.month, dayRaw.day).isBefore(today)) {
      day = DateTime(dayRaw.year, dayRaw.month, dayRaw.day);
    }
    if (slotRaw != null && slotRaw.isAfter(cityNow())) {
      slot = DateTime(slotRaw.year, slotRaw.month, slotRaw.day, slotRaw.hour, slotRaw.minute);
      day = DateTime(slot!.year, slot!.month, slot!.day);
    }
    final ids = d['photoIds'];
    if (ids is List) {
      for (final id in ids.whereType<String>().take(maxPhotos)) {
        try {
          final url = await api.photoUrl(id);
          photos.add(PhotoItem(localId: _photoSeq++, serverId: id, url: url, state: PhotoState.uploaded));
        } on Object {
          // the photo is gone (cleaned up) or not ours: it is dropped from the draft
        }
      }
    }
  }

  Map<String, Object?> _snapshot() => {
        'v': 1,
        'checkoutId': _checkoutId,
        'addressId': _addressId,
        'description': description,
        'urgent': urgent,
        'materialsNeeded': materialsNeeded,
        'day': _ymd(day),
        if (slot != null) 'slot': _isoWall(slot!),
        'photoIds': [for (final p in photos) if (p.state == PhotoState.uploaded && p.serverId != null) p.serverId],
        'street': street,
        'apartment': apartment,
        'entrance': entrance,
        'floor': floor,
        'addressComment': addressComment,
        if (hasPoint) ...{'latitude': latitude, 'longitude': longitude},
        'saveAddress': saveAddress,
      };

  static String _p2(int n) => n.toString().padLeft(2, '0');
  static String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_p2(d.month)}-${_p2(d.day)}';
  static String _isoWall(DateTime d) => '${_ymd(d)}T${_p2(d.hour)}:${_p2(d.minute)}:00';

  Timer? _draftTimer;
  bool get _blank => description.isEmpty && slot == null && photos.isEmpty && street.isEmpty && !urgent && !materialsNeeded;

  void _touch() {
    if (_disposed || result != null) return;
    notifyListeners();
    _draftTimer?.cancel();
    _draftTimer = Timer(draftDelay, flushDraft);
  }

  /// Writes the unfinished checkout to the server (best effort; the flow never blocks on it).
  Future<void> _draftWrite = Future.value();

  /// Draft writes run one after another, so they reach the server in call order and none can land after the order.
  Future<void> flushDraft() {
    _draftTimer?.cancel();
    if (result != null || _submitting) return Future.value();
    return _draftWrite = _draftWrite.then((_) => _sendDraft());
  }

  Future<void> _sendDraft() async {
    if (result != null || _submitting) return;
    try {
      if (_blank) {
        await api.deleteDraft(offer.id);
      } else {
        await api.saveDraft(offer.id, _snapshot());
      }
    } on Object {
      // offline: the next change tries again
    }
  }

  // ======================================================================================================================
  // date and time
  // ======================================================================================================================

  void pickDay(DateTime d) {
    final nd = DateTime(d.year, d.month, d.day);
    if (nd.isBefore(today)) return;
    day = nd;
    if (slot != null && DateTime(slot!.year, slot!.month, slot!.day) != nd) slot = null;
    loadSlots();
    _touch();
  }

  Future<void> loadSlots() async {
    final token = ++_slotToken;
    slotsState = LoadState.loading;
    notifyListeners();
    try {
      final list = await catalog.slots(offer.id, day);
      if (_disposed || token != _slotToken) return;
      final n = cityNow();
      slots = [for (final s in list) TimeSlot(s.start, available: s.available && s.start.isAfter(n))];
      slotsState = LoadState.ready;
      final picked = slot;
      if (picked != null && !slots.any((s) => s.start == picked && s.available)) slot = null; // gone or taken since it was saved
    } on Object {
      if (_disposed || token != _slotToken) return;
      slotsState = LoadState.failed;
    }
    notifyListeners();
  }

  void pickSlot(DateTime s) {
    if (!s.isAfter(cityNow())) return;
    slot = s;
    _touch();
  }

  // ======================================================================================================================
  // details
  // ======================================================================================================================

  void setDescription(String v) {
    description = v.length > maxDescription ? v.substring(0, maxDescription) : v;
    _touch();
  }

  void setUrgent(bool v) {
    urgent = v;
    _touch();
  }

  void setMaterials(bool v) {
    materialsNeeded = v;
    _touch();
  }

  bool get photosBusy => photos.any((p) => p.state == PhotoState.uploading);
  bool get photosFailed => photos.any((p) => p.state == PhotoState.failed);

  Future<void> addPhoto(PhotoSource source) async {
    if (photos.length >= maxPhotos) {
      notice = 'coPhotoLimit';
      notifyListeners();
      return;
    }
    PickedPhoto? picked;
    try {
      picked = await picker.pick(source);
    } on Object {
      if (_disposed) return;
      notice = 'coPhotoPickFailed';
      notifyListeners();
      return;
    }
    if (picked == null || _disposed) return;
    if (picked.bytes.length > maxPhotoBytes) {
      notice = 'coPhotoTooBig';
      notifyListeners();
      return;
    }
    final type = sniffImageType(picked.bytes);
    if (type == null) {
      notice = 'coPhotoBadType';
      notifyListeners();
      return;
    }
    if (photos.length >= maxPhotos) return; // two picks raced
    final item = PhotoItem(localId: _photoSeq++, bytes: picked.bytes, contentType: type);
    photos.add(item);
    notifyListeners();
    await _upload(item);
  }

  Future<void> retryPhoto(PhotoItem p) async {
    if (p.state != PhotoState.failed || p.bytes == null) return;
    final old = p.serverId;
    if (old != null) {
      p.serverId = null;
    }
    p.state = PhotoState.uploading;
    p.progress = 0;
    notifyListeners();
    if (old != null) {
      try {
        await api.deletePhoto(old); // frees the reservation the server counts against the limit
      } on Object {
        _pendingDeletes.add(old); // retried at submit
      }
    }
    await _upload(p);
  }

  Future<void> _upload(PhotoItem p) async {
    try {
      final ticket = await api.reservePhoto(p.contentType!, p.bytes!.length);
      p.serverId = ticket.id;
      await uploader.put(ticket.uploadUrl, p.bytes!, p.contentType!, (v) {
        if (_disposed || !photos.contains(p)) return;
        p.progress = v;
        notifyListeners();
      });
      if (!photos.contains(p)) {
        _discard(ticket.id); // removed while uploading
        return;
      }
      await api.confirmPhoto(ticket.id);
      p.state = PhotoState.uploaded;
    } on BookingApiException catch (e) {
      if (e.code == 'photo_limit') {
        photos.remove(p);
        notice = 'coPhotoLimit';
      } else {
        p.state = PhotoState.failed;
      }
    } on Object {
      p.state = PhotoState.failed;
    }
    if (!_disposed) _touch();
  }

  void removePhoto(PhotoItem p) {
    if (!photos.remove(p)) return;
    final id = p.serverId;
    if (id != null) _discard(id);
    _touch();
  }

  void _discard(String id) {
    api.deletePhoto(id).then<void>((_) {}, onError: (Object _) => _pendingDeletes.add(id));
  }

  Future<void> _flushDeletes() async {
    for (final id in _pendingDeletes.toList()) {
      try {
        await api.deletePhoto(id);
        _pendingDeletes.remove(id);
      } on Object {
        // retried at the next opportunity
      }
    }
  }

  /// Validation of the details step; returns the first problem's string key or null.
  String? get detailsProblem {
    if (slot == null) return 'coTimeRequired';
    if (description.length > maxDescription) return 'coDescriptionRequired';
    if (photosBusy || photosFailed) return photosFailed ? 'coPhotoFailed' : 'coPhotosWait';
    return null;
  }

  bool tryDetails() {
    showErrors = true;
    notifyListeners();
    return detailsProblem == null;
  }

  // ======================================================================================================================
  // address
  // ======================================================================================================================

  /// The user typed the address: the old point no longer describes it, so it is dropped (address and coordinates never disagree).
  void typeStreet(String v) {
    street = v;
    latitude = null;
    longitude = null;
    place = PlaceState.none;
    _geoTimer?.cancel();
    _geoToken++;
    _touch();
  }

  void setApartment(String v) {
    apartment = v;
    _touch();
  }

  void setEntrance(String v) {
    entrance = v;
    _touch();
  }

  void setFloor(String v) {
    floor = v;
    _touch();
  }

  void setAddressComment(String v) {
    addressComment = v;
    _touch();
  }

  void setSaveAddress(bool v) {
    saveAddress = v;
    _touch();
  }

  /// A found place or a point reached by the map becomes the address.
  void choosePlace(GeoPlace g) {
    street = g.street.isEmpty ? g.label : g.street;
    latitude = g.latitude;
    longitude = g.longitude;
    place = PlaceState.found;
    _geoTimer?.cancel();
    _geoToken++;
    _touch();
  }

  void chooseSaved(SavedAddress a) {
    street = a.street;
    apartment = a.apartment;
    entrance = a.entrance;
    floor = a.floor;
    addressComment = a.comment;
    latitude = a.latitude;
    longitude = a.longitude;
    place = hasPoint ? PlaceState.found : PlaceState.none;
    _geoTimer?.cancel();
    _geoToken++;
    _touch();
  }

  /// The user moved the map by hand: the centre is the new point; the address text follows once the map has been still for a moment.
  void mapMoved(double lat, double lon) {
    latitude = lat;
    longitude = lon;
    place = PlaceState.resolving;
    final token = ++_geoToken;
    _geoTimer?.cancel();
    _geoTimer = Timer(geoDelay, () => _reverse(lat, lon, token));
    notifyListeners();
  }

  Future<void> _reverse(double lat, double lon, int token) async {
    final c = offer.city;
    if (c == null) return;
    try {
      final g = await api.reverse(lat, lon, city: c, lang: lang);
      if (_disposed || token != _geoToken) return;
      if (g == null) {
        street = ''; // never keep the old street next to a new point
        place = PlaceState.notFound;
      } else {
        street = g.street.isEmpty ? g.label : g.street;
        place = PlaceState.found;
      }
    } on BookingApiException catch (e) {
      if (_disposed || token != _geoToken) return;
      street = '';
      place = e.code == 'address_not_found' ? PlaceState.notFound : PlaceState.failed;
    } on Object {
      if (_disposed || token != _geoToken) return;
      street = '';
      place = PlaceState.failed;
    }
    _touch();
  }

  /// "My location". Returns the position when it is inside the city so the screen can move the map; otherwise sets [notice].
  Future<LocationResult?> locate() async {
    if (locating) return null;
    final addressVersion = _geoToken;
    locating = true;
    notifyListeners();
    LocationResult r;
    try {
      r = await location.current();
    } on Object {
      r = const LocationResult(LocationStatus.unavailable);
    } finally {
      locating = false;
    }
    if (_disposed) return null;
    // Editing the address or moving the pin while GPS was pending takes precedence.
    if (addressVersion != _geoToken) {
      notifyListeners();
      return null;
    }
    if (r.status == LocationStatus.ok) {
      final lat = r.latitude, lon = r.longitude;
      if (lat == null || lon == null || !lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
        r = const LocationResult(LocationStatus.unavailable);
      }
    }
    switch (r.status) {
      case LocationStatus.ok:
        final c = city;
        if (c != null && !c.contains(r.latitude!, r.longitude!)) {
          notice = 'coLocOutside';
          notifyListeners();
          return null;
        }
        mapMoved(r.latitude!, r.longitude!);
        return r;
      case LocationStatus.denied:
        notice = 'coLocDenied';
      case LocationStatus.deniedForever:
        notice = 'coLocDeniedForever';
      case LocationStatus.serviceOff:
        notice = 'coLocOff';
      case LocationStatus.unavailable:
        notice = 'coLocUnavailable';
    }
    notifyListeners();
    return null;
  }

  /// Null when fine, otherwise the string key.
  String? get addressProblem {
    if (street.trim().isEmpty) return 'coAddressRequired';
    final c = city;
    if (hasPoint && c != null && !c.contains(latitude!, longitude!)) return 'coAddressOutside';
    return null;
  }

  bool tryAddress() {
    showErrors = true;
    notifyListeners();
    return addressProblem == null && place != PlaceState.resolving;
  }

  // ======================================================================================================================
  // confirm
  // ======================================================================================================================

  BookingDraft toDraft() => BookingDraft(
        service: offer,
        slot: slot!,
        street: street,
        apartment: apartment,
        comment: description,
        urgent: urgent,
        materialsNeeded: materialsNeeded,
        latitude: latitude,
        longitude: longitude,
        entrance: entrance,
        floor: floor,
        addressComment: addressComment,
        photoIds: [for (final p in photos) if (p.serverId != null) p.serverId!],
        checkoutId: _checkoutId,
      );

  /// Creates the order. Single flight: a second tap while one is running is ignored. A network failure keeps the same checkout id and
  /// content, so the retry is a replay on the server and never a second order.
  Future<CheckoutResult?> submit() async {
    if (_submitting || result != null) return result;
    if (detailsProblem != null || addressProblem != null) return null;
    _submitting = true;
    _draftTimer?.cancel();
    submitState = SubmitState.sending;
    notifyListeners();
    try {
      await _draftWrite;
      await _flushDeletes();
      final request = await booking.submit(toDraft());
      // A storage error after the server accepted the order must never offer resubmission.
      String? note;
      try {
        note = await _saveAddress();
      } on Object {
        note = 'coAddressNotSaved';
      }
      result = CheckoutResult(request, addressNote: note);
      submitState = SubmitState.idle;
    } on SlotTaken {
      submitState = SubmitState.slotTaken;
      unawaited(loadSlots());
    } on BookingApiException catch (e) {
      submitState = (e.status == 409 || e.status == 422 || e.status == 400 || e.status == 404) ? SubmitState.rejected : SubmitState.failed;
      if (e.code == 'slot_taken') {
        submitState = SubmitState.slotTaken;
        unawaited(loadSlots());
      }
    } on Object {
      submitState = SubmitState.failed;
    } finally {
      _submitting = false;
    }
    if (!_disposed) notifyListeners();
    return result;
  }

  Future<String?> _saveAddress() async {
    if (!saveAddress || alreadySaved != null) return null;
    final label = street.split(',').first.trim();
    final r = await addresses.save(
      id: _addressId,
      label: label,
      street: street,
      apartment: apartment,
      latitude: latitude,
      longitude: longitude,
      entrance: entrance,
      floor: floor,
      comment: addressComment,
    );
    return switch (r) {
      AddressSave.saved => null,
      AddressSave.limit => 'coAddressLimit',
      _ => 'coAddressNotSaved',
    };
  }

  /// After a rejected order the user goes back and edits; the error is cleared when they return to the confirmation.
  void clearSubmitError() {
    if (submitState == SubmitState.sending) return;
    submitState = SubmitState.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _draftTimer?.cancel();
    _geoTimer?.cancel();
    super.dispose();
  }
}
