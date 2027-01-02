import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
// The fake platform needs the interface package, which image_picker already brings in.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:zangar_device/zangar_device.dart';

/// Synthetic images only: the structure is real, the "pixels" are arbitrary bytes.
const _secret = 'SECRET-GPS';

List<int> _tiff(int orientation) => [
      0x49, 0x49, 0x2A, 0, 8, 0, 0, 0, // little endian
      1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0,
      0, 0, 0, 0,
      ..._secret.codeUnits,
    ];

List<int> _segment(int marker, List<int> body) => [0xFF, marker, (body.length + 2) >> 8, (body.length + 2) & 0xFF, ...body];

final _jfif = _segment(0xE0, 'JFIF\u0000\u0001\u0002'.codeUnits);
final _icc = _segment(0xE2, 'ICC_PROFILE\u0000profile'.codeUnits);
final _sos = _segment(0xDA, [1, 1, 0, 0, 63, 0]);
const _scan = [0x12, 0xFF, 0x00, 0x34, 0xFF, 0xD0, 0x56];

Uint8List _jpeg(int orientation) => Uint8List.fromList([
      0xFF, 0xD8,
      ..._jfif,
      ..._segment(0xE1, [...'Exif\u0000\u0000'.codeUnits, ..._tiff(orientation)]),
      ..._segment(0xE1, 'http://ns.adobe.com/xap/1.0/\u0000$_secret'.codeUnits),
      ..._icc,
      ..._segment(0xE2, 'MPF\u0000$_secret'.codeUnits),
      ..._segment(0xED, _secret.codeUnits),
      ..._segment(0xFE, _secret.codeUnits),
      ..._sos, ..._scan,
      0xFF, 0xD9,
      ..._secret.codeUnits, // appended trailer (motion photo, second image)
    ]);

List<int> _u32(int v, [Endian e = Endian.big]) => Uint8List(4)..buffer.asByteData().setUint32(0, v, e);

List<int> _pngChunk(String type, List<int> data) => [..._u32(data.length), ...type.codeUnits, ...data, 1, 2, 3, 4];

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

List<int> _riffChunk(String type, List<int> data) =>
    [...type.codeUnits, ..._u32(data.length, Endian.little), ...data, if (data.length.isOdd) 0];

Uint8List _riff(List<int> chunks) =>
    Uint8List.fromList([...'RIFF'.codeUnits, ..._u32(chunks.length + 4, Endian.little), ...'WEBP'.codeUnits, ...chunks]);

bool _leaks(Uint8List b) => latin1.decode(b).contains(_secret);

class _FakePicker extends ImagePickerPlatform {
  _FakePicker(this.file);
  final XFile file;

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async => file;

  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async => [file, file];
}

void main() {
  test('JPEG keeps pixels, profile and orientation, drops everything else', () {
    final clean = stripImageMetadata(_jpeg(6));
    final exif = _segment(0xE1, [
      ...'Exif\u0000\u0000'.codeUnits,
      0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0, //
    ]);
    expect(clean, [0xFF, 0xD8, ..._jfif, ...exif, ..._icc, ..._sos, ..._scan, 0xFF, 0xD9]);
    expect(stripImageMetadata(clean), clean, reason: 'the rewritten orientation is read back');
  });

  test('an upright JPEG carries no EXIF at all', () {
    expect(stripImageMetadata(_jpeg(1)), [0xFF, 0xD8, ..._jfif, ..._icc, ..._sos, ..._scan, 0xFF, 0xD9]);
  });

  test('a progressive JPEG keeps every scan', () {
    final tables = _segment(0xC4, [0, 1, 2]);
    final source = [0xFF, 0xD8, ..._sos, ..._scan, ...tables, ..._sos, ..._scan, 0xFF, 0xD9];
    expect(stripImageMetadata(Uint8List.fromList(source)), source);
  });

  test('a JPEG with a broken segment length is refused, not passed on', () {
    expect(() => stripImageMetadata(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1, 0xFF, 0xFF, 1])), throwsFormatException);
  });

  test('PNG drops text, time and EXIF chunks and keeps the orientation', () {
    final header = _pngChunk('IHDR', List.filled(13, 1));
    final data = _pngChunk('IDAT', [9, 9, 9]);
    final end = _pngChunk('IEND', []);
    final source = Uint8List.fromList([
      ..._pngSignature, ...header,
      ..._pngChunk('tEXt', _secret.codeUnits), ..._pngChunk('iTXt', _secret.codeUnits),
      ..._pngChunk('eXIf', _tiff(8)), ..._pngChunk('tIME', List.filled(7, 0)),
      ...data, ...end, ..._secret.codeUnits,
    ]);
    final clean = stripImageMetadata(source);
    expect(_leaks(clean), isFalse);
    final exifLength = 12 + 26;
    final at = _pngSignature.length + header.length;
    expect(clean.sublist(0, at), [..._pngSignature, ...header]);
    expect(latin1.decode(clean.sublist(at + 4, at + 8)), 'eXIf');
    expect(clean[at + 8 + 19], 8);
    expect(clean.sublist(at + 8 + 26, at + exifLength), [134, 88, 48, 52], reason: 'CRC as computed by zlib');
    expect(clean.sublist(at + exifLength), [...data, ...end]);
    expect(stripImageMetadata(clean), clean);
  });

  test('WebP drops EXIF and XMP, updates flags and size, keeps the orientation', () {
    final pixels = _riffChunk('VP8 ', [1, 2, 3]);
    Uint8List webp(int orientation) => _riff([
          ..._riffChunk('VP8X', [0x0C, 0, 0, 0, 1, 0, 0, 1, 0, 0]),
          ...pixels,
          ..._riffChunk('EXIF', _tiff(orientation)),
          ..._riffChunk('XMP ', _secret.codeUnits),
        ]);
    final upright = stripImageMetadata(webp(1));
    expect(upright, _riff([..._riffChunk('VP8X', [0, 0, 0, 0, 1, 0, 0, 1, 0, 0]), ...pixels]));
    final rotated = stripImageMetadata(webp(3));
    expect(_leaks(rotated), isFalse);
    expect(rotated[20], 0x08);
    expect(stripImageMetadata(rotated), rotated);
  });

  test('WebP cuts bytes after the declared size', () {
    final image = _riff([..._riffChunk('VP8 ', [1, 2, 3])]);
    expect(stripImageMetadata(Uint8List.fromList([...image, ...List.filled(12, 0x7F)])), image);
  });

  test('other formats are left alone', () {
    final gif = Uint8List.fromList('GIF89a'.codeUnits);
    expect(stripImageMetadata(gif), same(gif));
  });

  test('every DevicePicker result is already clean', () async {
    final before = ImagePickerPlatform.instance;
    addTearDown(() => ImagePickerPlatform.instance = before);
    ImagePickerPlatform.instance = _FakePicker(XFile.fromData(_jpeg(6), path: '/tmp/photo.jpg'));
    final one = await DevicePicker('test').pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    final many = await DevicePicker('test').pickMultiImage(limit: 2, requestFullMetadata: false);
    expect(one!.name, 'photo.jpg');
    for (final file in [one, ...many]) {
      final bytes = await file.readAsBytes();
      expect(_leaks(bytes), isFalse);
      expect(await file.length(), bytes.length);
    }
  });
}
