import 'package:chilleast_core/chilleast_core.dart' as core;

import '../../../core/exceptions/app_exceptions.dart';

export 'package:chilleast_core/chilleast_core.dart' show decodeCimsUri;

/// Delegates to [core.trustedSsoUri] and maps [core.AuthException] to
/// [AuthException] for Flutter callers/tests.
Uri trustedSsoUri(Uri uri) {
  try {
    return core.trustedSsoUri(uri);
  } on core.AuthException catch (e) {
    throw AuthException(e.message, code: e.code);
  }
}

/// Delegates to [core.encryptCimsPassword] and maps [core.AuthException] to
/// [AuthException].
String encryptCimsPassword(
  String publicKeyBase64,
  String encryptor,
  String password,
  String token,
) {
  try {
    return core.encryptCimsPassword(
      publicKeyBase64,
      encryptor,
      password,
      token,
    );
  } on core.AuthException catch (e) {
    throw AuthException(e.message, code: e.code);
  }
}

/// Thin Flutter wrapper around [core.CimsLoginBootstrap] mapping
/// [core.AuthException] to [AuthException].
class CimsLoginBootstrap {
  CimsLoginBootstrap._(this._inner);

  final core.CimsLoginBootstrap _inner;

  Uri get parentUri => _inner.parentUri;
  Uri get authBase => _inner.authBase;
  Uri get postUri => _inner.postUri;
  String get sign => _inner.sign;
  String get appSignature => _inner.appSignature;
  String get appUrl => _inner.appUrl;
  String get signatureField => _inner.signatureField;
  Uri get iframeUri => _inner.iframeUri;
  List<MapEntry<String, String>> get fields => _inner.fields;

  static CimsLoginBootstrap parse(String html, Uri pageUri) {
    try {
      return CimsLoginBootstrap._(core.CimsLoginBootstrap.parse(html, pageUri));
    } on core.AuthException catch (e) {
      throw AuthException(e.message, code: e.code);
    }
  }
}
