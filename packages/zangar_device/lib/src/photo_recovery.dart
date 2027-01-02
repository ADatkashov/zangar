import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'image_metadata.dart';
import 'recovery_dialog.dart';

/// Android keeps at most one lost picker result per application. Only the owner
/// and purpose are persisted here. File paths and bytes stay out of the store.
class PhotoRecovery {
  PhotoRecovery({required this.store, required this.owner, required this.retrieve, required this.confirm});

  final SecureStore store;
  final String? Function() owner;
  final Future<List<XFile>> Function() retrieve;
  final Future<bool?> Function(List<XFile>) confirm;
  static const _key = 'zangar.pendingPicker.v1';
  static PhotoRecovery? _active;
  StreamSubscription<void>? _signOut;
  bool _busy = false;
  int _generation = 0;

  static PhotoRecovery? attach(AppLock? lock, GlobalKey<NavigatorState> navigator, SecureStore store) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || lock == null) return null;
    final recovery = PhotoRecovery(
      store: store,
      owner: () => lock.locked || lock.session.state != AuthState.authenticated ? null : lock.session.userId,
      retrieve: () async {
        final lost = await ImagePicker().retrieveLostData();
        return lost.files ?? const [];
      },
      confirm: (files) async {
        final context = navigator.currentState?.overlay?.context;
        if (context == null || lock.locked) return null;
        return confirmRecoveredImages(context, files);
      },
    );
    recovery._signOut = lock.signedOut.listen((_) => recovery.invalidate());
    return _active = recovery;
  }

  void invalidate() {
    _generation++;
    unawaited(_clear());
  }

  void dispose() {
    _generation++;
    if (identical(_active, this)) _active = null;
    unawaited(_signOut?.cancel());
  }

  Future<void> _clear() async {
    try {
      await store.delete(_key);
    } on Object {
      // The plugin result is consumed once and a marker also expires.
    }
  }

  bool _matches(String? raw, String user, String purpose) {
    if (raw == null) return false;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final age = DateTime.now().millisecondsSinceEpoch - (m['at'] as int);
    return age >= 0 && age < const Duration(hours: 1).inMilliseconds &&
        m['owner'] == user && m['purpose'] == purpose;
  }

  Future<List<XFile>> pick(String purpose, int limit, Future<List<XFile>> Function() open) async {
    if (_busy) return const [];
    final user = owner();
    if (user == null || user.isEmpty) return const [];
    final generation = _generation;
    bool stillHere() => generation == _generation && owner() == user;
    _busy = true;
    try {
      List<XFile> recovered = const [];
      try {
        final lost = await retrieve();
        if (lost.isNotEmpty && lost.length <= limit && _matches(await store.read(_key), user, purpose)) {
          recovered = lost;
        }
      } on Object {
        // A broken picker cache must not prevent a new selection.
      }
      await _clear();
      if (!stillHere()) return const [];
      if (recovered.isNotEmpty) {
        final use = await confirm(recovered);
        if (!stillHere() || use == null) return const [];
        if (use) return recovered;
      }
      try {
        await store.write(_key, jsonEncode({
          'owner': user, 'purpose': purpose, 'at': DateTime.now().millisecondsSinceEpoch,
        }));
      } on Object {
        // Normal selection can continue, but no recovery without a matching marker.
      }
      if (!stillHere()) return const [];
      final files = await open();
      return stillHere() ? files : const [];
    } finally {
      await _clear();
      _busy = false;
    }
  }
}

/// Preserves image_picker's native behavior on iOS and web, except that every picked or
/// recovered photo comes back without location and device metadata: all uploads go through here.
class DevicePicker {
  DevicePicker(this.purpose);
  final String purpose;
  final _picker = ImagePicker();

  Future<XFile?> pickImage({required ImageSource source, required bool requestFullMetadata,
      double? maxWidth, double? maxHeight, int? imageQuality}) async {
    Future<XFile?> open() => _picker.pickImage(source: source, requestFullMetadata: requestFullMetadata,
        maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: imageQuality);
    final queue = PhotoRecovery._active;
    final file = queue == null
        ? await open()
        : (await queue.pick('$purpose.single', 1, () async => [?await open()])).firstOrNull;
    return file == null ? null : _withoutMetadata(file);
  }

  Future<List<XFile>> pickMultiImage({required int limit, required bool requestFullMetadata,
      double? maxWidth, double? maxHeight, int? imageQuality}) async {
    Future<List<XFile>> open() => _picker.pickMultiImage(limit: limit, requestFullMetadata: requestFullMetadata,
        maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: imageQuality);
    final files = await (PhotoRecovery._active?.pick('$purpose.multi', limit, open) ?? open());
    return [for (final file in files) await _withoutMetadata(file)];
  }

  Future<XFile> _withoutMetadata(XFile file) async => XFile.fromData(
        stripImageMetadata(await file.readAsBytes()),
        path: file.path,
        name: file.name,
        mimeType: file.mimeType,
      );
}
