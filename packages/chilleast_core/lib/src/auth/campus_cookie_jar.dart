import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:meta/meta.dart';

import '../contracts/campus_exception.dart';

/// Pure-Dart HTTP cookie representation with explicit host-only vs domain scope.
@immutable
class CampusCookie {
  const CampusCookie({
    required this.name,
    required this.value,
    required this.domain,
    required this.path,
    required this.hostOnly,
    this.expires,
    this.secure = false,
    this.httpOnly = false,
    this.sameSite,
  });

  factory CampusCookie.fromJson(Map<String, dynamic> json) {
    final expiresMs = json['expiresMs'];
    return CampusCookie(
      name: json['name'] as String,
      value: json['value'] as String,
      domain: (json['domain'] as String).toLowerCase(),
      path: json['path'] as String? ?? '/',
      hostOnly: json['hostOnly'] as bool? ?? true,
      expires: expiresMs is int
          ? DateTime.fromMillisecondsSinceEpoch(expiresMs, isUtc: true)
          : null,
      secure: json['secure'] as bool? ?? false,
      httpOnly: json['httpOnly'] as bool? ?? false,
      sameSite: json['sameSite'] as String?,
    );
  }

  final String name;
  final String value;

  /// Lowercase domain without leading dot. Equal to request host when [hostOnly].
  final String domain;
  final String path;
  final bool hostOnly;
  final DateTime? expires;
  final bool secure;
  final bool httpOnly;
  final String? sameSite;

  String get storageKey =>
      '${hostOnly ? 'host' : 'domain'}:$domain|$path|$name';

  bool isExpiredAt(DateTime now) =>
      expires != null && !expires!.isAfter(now);

  bool matches(Uri uri, {DateTime? now}) {
    final checkTime = now ?? DateTime.now().toUtc();
    if (isExpiredAt(checkTime)) return false;
    if (secure && uri.scheme != 'https') return false;

    final host = uri.host.toLowerCase();
    if (hostOnly) {
      if (host != domain) return false;
    } else {
      if (host != domain && !host.endsWith('.$domain')) return false;
    }

    final reqPath = uri.path.isEmpty ? '/' : uri.path;
    return pathMatches(path, reqPath);
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'value': value,
        'domain': domain,
        'path': path,
        'hostOnly': hostOnly,
        if (expires != null) 'expiresMs': expires!.millisecondsSinceEpoch,
        if (secure) 'secure': true,
        if (httpOnly) 'httpOnly': true,
        if (sameSite != null) 'sameSite': sameSite,
      };

  /// RFC 6265 path matching.
  static bool pathMatches(String cookiePath, String requestPath) {
    if (cookiePath == requestPath) return true;
    if (!requestPath.startsWith(cookiePath)) return false;
    if (cookiePath.endsWith('/')) return true;
    return requestPath.length > cookiePath.length &&
        requestPath[cookiePath.length] == '/';
  }

  /// Splits potentially folded `Set-Cookie` headers without breaking `Expires`
  /// timestamps that contain commas.
  static List<String> splitSetCookieHeaders(List<String> headers) {
    final result = <String>[];
    for (final header in headers) {
      if (header.trim().isEmpty) continue;
      for (final part in header.split(RegExp(r',(?=\s*[^;,=\s]+=)'))) {
        final trimmed = part.trim();
        if (trimmed.isNotEmpty) result.add(trimmed);
      }
    }
    return result;
  }

  /// Parses a single `Set-Cookie` header against [requestUri].
  ///
  /// Throws [AuthException] if the cookie specifies a `Domain` that does not
  /// domain-match [requestUri.host].
  static CampusCookie? parseSetCookie(
    String header,
    Uri requestUri, {
    DateTime? now,
  }) {
    final parts = header.split(';');
    if (parts.isEmpty) return null;
    final first = parts.first.trim();
    final eq = first.indexOf('=');
    if (eq <= 0) return null;

    final name = first.substring(0, eq).trim();
    final value = first.substring(eq + 1).trim();
    if (name.isEmpty) return null;

    String? domainAttr;
    String? pathAttr;
    DateTime? expires;
    var hasMaxAge = false;
    var secure = false;
    var httpOnly = false;
    String? sameSite;

    final currentTime = (now ?? DateTime.now()).toUtc();

    for (var i = 1; i < parts.length; i++) {
      final attr = parts[i].trim();
      if (attr.isEmpty) continue;
      final sep = attr.indexOf('=');
      final key = (sep < 0 ? attr : attr.substring(0, sep)).trim().toLowerCase();
      final attrValue = sep < 0 ? '' : attr.substring(sep + 1).trim();

      switch (key) {
        case 'domain':
          final normalized =
              attrValue.replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
          if (normalized.isNotEmpty) domainAttr = normalized;
        case 'path':
          if (attrValue.startsWith('/')) pathAttr = attrValue;
        case 'max-age':
          final seconds = int.tryParse(attrValue);
          if (seconds != null) {
            hasMaxAge = true;
            expires = seconds <= 0
                ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
                : currentTime.add(Duration(seconds: seconds));
          }
        case 'expires':
          if (!hasMaxAge) {
            try {
              expires = HttpDate.parse(attrValue).toUtc();
            } catch (_) {
              // Ignore unparseable Expires attributes per RFC 6265.
            }
          }
        case 'secure':
          secure = true;
        case 'httponly':
          httpOnly = true;
        case 'samesite':
          if (attrValue.isNotEmpty) sameSite = attrValue.toLowerCase();
      }
    }

    final reqHost = requestUri.host.toLowerCase();
    if (domainAttr != null &&
        reqHost != domainAttr &&
        !reqHost.endsWith('.$domainAttr')) {
      throw AuthException('认证响应包含非预期域名的 Cookie: $domainAttr');
    }

    final hostOnly = domainAttr == null;
    final effectiveDomain = domainAttr ?? reqHost;
    final effectivePath = pathAttr ?? _defaultPath(requestUri);

    return CampusCookie(
      name: name,
      value: value,
      domain: effectiveDomain,
      path: effectivePath,
      hostOnly: hostOnly,
      expires: expires,
      secure: secure,
      httpOnly: httpOnly,
      sameSite: sameSite,
    );
  }

  static String _defaultPath(Uri uri) {
    final p = uri.path;
    final slash = p.lastIndexOf('/');
    return slash <= 0 ? '/' : p.substring(0, slash);
  }
}

/// Pure-Dart cookie jar with strict host-only isolation and JSON serialization.
///
/// Unlike `dio_cookie_manager`, cookies are stored strictly against the origin
/// that emitted the `Set-Cookie` header, never copied across redirect targets.
class CampusCookieJar {
  CampusCookieJar([Iterable<CampusCookie>? initialCookies]) {
    if (initialCookies != null) {
      for (final cookie in initialCookies) {
        _cookies[cookie.storageKey] = cookie;
      }
    }
  }

  factory CampusCookieJar.fromJson(List<dynamic> json) {
    final cookies = json
        .whereType<Map<String, dynamic>>()
        .map(CampusCookie.fromJson)
        .toList();
    return CampusCookieJar(cookies);
  }

  factory CampusCookieJar.fromJsonString(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List) {
      throw const FormatException('Invalid cookie jar JSON');
    }
    return CampusCookieJar.fromJson(
      decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
  }

  final Map<String, CampusCookie> _cookies = {};

  int get length => _cookies.length;
  bool get isEmpty => _cookies.isEmpty;
  bool get isNotEmpty => _cookies.isNotEmpty;

  List<CampusCookie> get allCookies => List.unmodifiable(_cookies.values);

  /// Parses and stores `Set-Cookie` headers received from [requestUri].
  void absorbFromResponse(
    Uri requestUri,
    List<String> setCookieHeaders, {
    DateTime? now,
  }) {
    if (setCookieHeaders.isEmpty) return;
    final checkTime = (now ?? DateTime.now()).toUtc();
    for (final raw in CampusCookie.splitSetCookieHeaders(setCookieHeaders)) {
      final cookie =
          CampusCookie.parseSetCookie(raw, requestUri, now: checkTime);
      if (cookie == null) continue;
      if (cookie.isExpiredAt(checkTime)) {
        _cookies.remove(cookie.storageKey);
      } else {
        _cookies[cookie.storageKey] = cookie;
      }
    }
  }

  /// Inserts or updates pre-built cookies.
  void setCookies(Iterable<CampusCookie> cookies, {DateTime? now}) {
    final checkTime = (now ?? DateTime.now()).toUtc();
    for (final cookie in cookies) {
      if (cookie.isExpiredAt(checkTime)) {
        _cookies.remove(cookie.storageKey);
      } else {
        _cookies[cookie.storageKey] = cookie;
      }
    }
  }

  /// Returns non-expired cookies matching [uri], sorted longest path first.
  List<CampusCookie> cookiesFor(Uri uri, {DateTime? now}) {
    final checkTime = (now ?? DateTime.now()).toUtc();
    final matched = _cookies.values
        .where((c) => c.matches(uri, now: checkTime))
        .toList()
      ..sort((a, b) => b.path.length.compareTo(a.path.length));
    return matched;
  }

  /// Formats the `Cookie` request header value for [uri], or `null` if none.
  String? cookieHeaderFor(Uri uri, {DateTime? now}) {
    final matched = cookiesFor(uri, now: now);
    if (matched.isEmpty) return null;
    return matched.map((c) => '${c.name}=${c.value}').join('; ');
  }

  /// Returns `true` if a non-expired cookie named [name] applies to [host].
  bool hasCookie(String host, String name, {DateTime? now}) {
    return getCookie(host, name, now: now) != null;
  }

  /// Returns the matching non-expired cookie for [host] and [name], if any.
  CampusCookie? getCookie(String host, String name, {DateTime? now}) {
    final checkTime = (now ?? DateTime.now()).toUtc();
    final normalizedHost = host.toLowerCase();
    for (final cookie in _cookies.values) {
      if (cookie.name != name || cookie.isExpiredAt(checkTime)) continue;
      if (cookie.hostOnly) {
        if (cookie.domain == normalizedHost) return cookie;
      } else {
        if (normalizedHost == cookie.domain ||
            normalizedHost.endsWith('.${cookie.domain}')) {
          return cookie;
        }
      }
    }
    return null;
  }

  /// Removes cookies scoped to [host] (and optionally subdomains).
  void deleteHost(String host, {bool includeSubdomains = false}) {
    final normalized = host.toLowerCase();
    _cookies.removeWhere((_, cookie) {
      if (cookie.domain == normalized) return true;
      if (includeSubdomains && cookie.domain.endsWith('.$normalized')) {
        return true;
      }
      return false;
    });
  }

  void clear() => _cookies.clear();

  CampusCookieJar clone() => CampusCookieJar(_cookies.values);

  List<Map<String, dynamic>> toJson() =>
      _cookies.values.map((c) => c.toJson()).toList();

  String toJsonString() => jsonEncode(toJson());
}
