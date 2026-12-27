import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/checkout/address_map.dart';
import 'package:zangar_client/checkout/checkout_api.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/checkout/photo_io.dart';

/// Platform doubles of the checkout (camera/gallery, upload, location, map). Tests only; the data always comes from FakeBackend.

/// Starts like a JPEG (passes the type check) but is only filler: for size checks, never decoded.
Uint8List fakeJpeg([int size = 2048]) => Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(size, 7)]);

/// A real 1x1 PNG: the preview can decode it.
final Uint8List fakePng = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

class FakePicker implements PhotoPicker {
  final queue = <PickedPhoto?>[];
  Object? error;
  int calls = 0;
  PhotoSource? lastSource;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    calls++;
    lastSource = source;
    if (error != null) throw error!;
    return queue.isEmpty ? PickedPhoto(fakePng, 'image/png') : queue.removeAt(0);
  }
}

class FakeUploader implements PhotoUploader {
  final puts = <String>[];
  Object? error;
  Completer<void>? gate;

  @override
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress) async {
    puts.add(url);
    onProgress(0.5);
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    onProgress(1);
  }
}

class FakeLocation implements LocationSource {
  Completer<LocationResult>? pending;
  LocationResult result = const LocationResult(LocationStatus.ok, latitude: 43.2389, longitude: 76.8897);
  int calls = 0;

  @override
  Future<LocationResult> current() async {
    calls++;
    return pending?.future ?? Future.value(result);
  }
}

/// A stand-in for the interactive map: the test moves it with [FakeMapHandle.pan] like a finger would.
class FakeMapHandle {
  void Function(double lat, double lon, bool byUser)? onCenter;
  AddressMapController? controller;
  double? initialLat, initialLon;

  void pan(double lat, double lon) => onCenter?.call(lat, lon, true);

  AddressMapBuilder get builder => (context, {required controller, required initialLat, required initialLon, required initialZoom, required onCenter, required dark}) {
        this.controller = controller;
        this.onCenter = onCenter;
        this.initialLat = initialLat;
        this.initialLon = initialLon;
        return ColoredBox(key: const Key('fake-map'), color: dark ? const Color(0xFF223344) : const Color(0xFFCCDDEE));
      };
}
