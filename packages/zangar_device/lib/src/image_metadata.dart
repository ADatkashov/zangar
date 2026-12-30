import 'dart:typed_data';

/// Removes location, device and other descriptive metadata from a JPEG, PNG or WebP
/// without re-encoding: pixels and colour profile are kept byte for byte, and the EXIF
/// orientation survives as the only tag. Data after the end of the image is cut off.
/// Other formats are returned unchanged (the upload services refuse them).
/// Throws [FormatException] when the file is too damaged to be cleaned.
Uint8List stripImageMetadata(Uint8List b) {
  if (_has(b, 0, const [0xFF, 0xD8, 0xFF])) return _jpeg(b);
  if (_has(b, 0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return _png(b);
  if (_has(b, 0, 'RIFF'.codeUnits) && _has(b, 8, 'WEBP'.codeUnits)) return _webp(b);
  return b;
}

bool _has(Uint8List b, int at, List<int> expected) {
  if (at + expected.length > b.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (b[at + i] != expected[i]) return false;
  }
  return true;
}

Uint8List _slice(Uint8List b, int start, int end) {
  if (end > b.length || end < start) throw const FormatException('damaged image');
  return Uint8List.sublistView(b, start, end);
}

Uint8List _join(List<List<int>> parts) {
  final out = BytesBuilder(copy: false);
  parts.forEach(out.add);
  return out.takeBytes();
}

Uint8List _u32(int value, [Endian endian = Endian.big]) => Uint8List(4)..buffer.asByteData().setUint32(0, value, endian);

/// EXIF orientation (2..8) of a TIFF block, with or without the "Exif" prefix; null when absent or upright.
int? _orientation(Uint8List exif) {
  final tiff = _has(exif, 0, 'Exif\u0000\u0000'.codeUnits) ? Uint8List.sublistView(exif, 6) : exif;
  if (tiff.length < 8) return null;
  final data = ByteData.sublistView(tiff);
  final endian = tiff[0] == 0x49 ? Endian.little : Endian.big;
  final ifd = data.getUint32(4, endian);
  if (ifd + 2 > tiff.length) return null;
  final count = data.getUint16(ifd, endian);
  for (var at = ifd + 2; at < ifd + 2 + count * 12 && at + 12 <= tiff.length; at += 12) {
    if (data.getUint16(at, endian) != 0x0112) continue;
    final value = data.getUint16(at + 8, endian);
    return value >= 2 && value <= 8 ? value : null;
  }
  return null;
}

/// A TIFF block holding the orientation and nothing else.
List<int> _orientationOnly(int value) => [
      0x4D, 0x4D, 0x00, 0x2A, 0, 0, 0, 8, // header, first directory at 8
      0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, value, 0, 0, // one SHORT entry
      0, 0, 0, 0, // no further directory
    ];

Uint8List _jpeg(Uint8List b) {
  final kept = <List<int>>[];
  int? orientation;
  var at = 2;
  while (at + 1 < b.length) {
    final marker = b[at + 1];
    if (b[at] != 0xFF || marker == 0xFF) {
      at++; // stray and fill bytes, ignored by decoders
      continue;
    }
    if (marker == 0xD9) break;
    final end = _segmentEnd(b, at);
    final segment = _slice(b, at, end);
    if (marker == 0xE1) orientation ??= _orientation(Uint8List.sublistView(segment, 4));
    if (_keepJpegSegment(marker, segment)) kept.add(segment);
    at = end;
    if (marker == 0xDA) {
      at = _scanEnd(b, end);
      kept.add(_slice(b, end, at));
    }
  }
  if (orientation != null) {
    final jfif = kept.isNotEmpty && kept.first[1] == 0xE0;
    kept.insert(jfif ? 1 : 0, [0xFF, 0xE1, 0, 34, ...'Exif\u0000\u0000'.codeUnits, ..._orientationOnly(orientation)]);
  }
  return _join([
    const [0xFF, 0xD8],
    ...kept,
    const [0xFF, 0xD9],
  ]);
}

int _segmentEnd(Uint8List b, int at) {
  final marker = b[at + 1];
  if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) return at + 2;
  if (at + 4 > b.length) throw const FormatException('damaged image');
  final length = (b[at + 2] << 8) | b[at + 3];
  if (length < 2) throw const FormatException('damaged image');
  return at + 2 + length;
}

/// Where the compressed data starting at [at] stops: the next real marker.
int _scanEnd(Uint8List b, int at) {
  for (var i = at; i + 1 < b.length; i++) {
    final next = b[i + 1];
    if (b[i] == 0xFF && next != 0x00 && next != 0xFF && (next < 0xD0 || next > 0xD7)) return i;
  }
  return b.length;
}

/// Image structure, the JFIF header, the ICC profile and the Adobe colour transform stay.
bool _keepJpegSegment(int marker, Uint8List segment) {
  if (marker == 0xFE) return false; // comment
  if (marker < 0xE0 || marker > 0xEF) return true;
  return switch (marker) {
    0xE0 => _has(segment, 4, 'JFIF\u0000'.codeUnits),
    0xE2 => _has(segment, 4, 'ICC_PROFILE\u0000'.codeUnits),
    0xEE => _has(segment, 4, 'Adobe'.codeUnits),
    _ => false,
  };
}

const _pngChunks = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'cHRM', 'gAMA', 'iCCP', 'sBIT', 'sRGB', 'cICP', 'bKGD', 'hIST', //
  'pHYs', 'sPLT', 'acTL', 'fcTL', 'fdAT',
};

Uint8List _png(Uint8List b) {
  final kept = <List<int>>[_slice(b, 0, 8)];
  int? orientation;
  var at = 8;
  var type = '';
  while (type != 'IEND' && at + 8 <= b.length) {
    final length = ByteData.sublistView(b).getUint32(at);
    final chunk = _slice(b, at, at + 12 + length);
    type = String.fromCharCodes(chunk, 4, 8);
    if (type == 'eXIf') orientation ??= _orientation(Uint8List.sublistView(chunk, 8, 8 + length));
    if (_pngChunks.contains(type)) kept.add(chunk);
    at += chunk.length;
  }
  if (orientation != null && kept.length > 1) {
    final body = [...'eXIf'.codeUnits, ..._orientationOnly(orientation)];
    kept.insert(2, [..._u32(body.length - 4), ...body, ..._u32(_crc32(body))]); // right after IHDR
  }
  return _join(kept);
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) == 1 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

const _webpChunks = {'VP8 ', 'VP8L', 'VP8X', 'ALPH', 'ANIM', 'ANMF', 'ICCP'};

Uint8List _webp(Uint8List b) {
  final kept = <Uint8List>[];
  int? orientation;
  var at = 12;
  // Bytes past the declared size are not part of the image and are cut off.
  final declared = 8 + ByteData.sublistView(b).getUint32(4, Endian.little);
  final end = declared < b.length ? declared : b.length;
  while (at + 8 <= end) {
    final length = ByteData.sublistView(b).getUint32(at + 4, Endian.little);
    final padded = at + 8 + length + (length & 1);
    final chunk = _slice(b, at, padded == b.length + 1 ? b.length : padded);
    final type = String.fromCharCodes(chunk, 0, 4);
    if (type == 'EXIF') orientation ??= _orientation(Uint8List.sublistView(chunk, 8, 8 + length));
    if (_webpChunks.contains(type)) kept.add(Uint8List.fromList(chunk));
    at += chunk.length;
  }
  if (!kept.any((c) => const {'VP8 ', 'VP8L', 'ANMF'}.contains(String.fromCharCodes(c, 0, 4)))) {
    throw const FormatException('damaged image');
  }
  _rewriteWebpFlags(kept, orientation);
  final body = _join(kept);
  return _join(['RIFF'.codeUnits, _u32(body.length + 4, Endian.little), 'WEBP'.codeUnits, body]);
}

/// Clears the EXIF and XMP flags of the extended header and adds the orientation back.
void _rewriteWebpFlags(List<Uint8List> chunks, int? orientation) {
  if (chunks.isEmpty || chunks.first.length < 9 || String.fromCharCodes(chunks.first, 0, 4) != 'VP8X') return;
  chunks.first[8] &= ~0x0C;
  if (orientation == null) return;
  chunks.first[8] |= 0x08;
  final tiff = _orientationOnly(orientation);
  chunks.add(Uint8List.fromList([...'EXIF'.codeUnits, ..._u32(tiff.length, Endian.little), ...tiff]));
}
