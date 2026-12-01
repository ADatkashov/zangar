import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

String _b64url(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// RFC 7636 S256 challenge for [verifier].
String pkceChallenge(String verifier) => _b64url(sha256.convert(ascii.encode(verifier)).bytes);

String _random(int bytes, Random rng) => _b64url(List<int>.generate(bytes, (_) => rng.nextInt(256)));

/// One authorization attempt: fresh verifier, state and nonce from a cryptographically secure source.
class PkceSession {
  PkceSession({Random? random})
      : verifier = _random(48, random ?? Random.secure()),
        state = _random(24, random ?? Random.secure()),
        nonce = _random(24, random ?? Random.secure());

  final String verifier;
  final String state;
  final String nonce;

  String get challenge => pkceChallenge(verifier);
}
