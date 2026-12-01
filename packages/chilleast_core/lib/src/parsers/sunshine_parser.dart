import 'dart:convert';
import 'package:fast_gbk/fast_gbk.dart';

/// Pure-Dart GBK encoding/decoding helpers for `sun.hunau.edu.cn`.
class SunshineParser {
  SunshineParser._();

  /// Decodes GBK bytes to String, falling back to UTF-8 on malformed input.
  static String decodeGbkBytes(List<int> responseBytes) {
    try {
      return gbk.decode(responseBytes);
    } catch (_) {
      return utf8.decode(responseBytes, allowMalformed: true);
    }
  }

  /// Encodes form fields using GBK percent-encoding as required by ASP.NET
  /// (`charset=gb2312`). Unencodable characters (e.g. emoji) are dropped.
  static String encodeGbkForm(Map<String, String> fields) {
    final buffer = StringBuffer();
    for (final entry in fields.entries) {
      if (buffer.isNotEmpty) buffer.write('&');
      buffer
        ..write(_gbkPercentEncode(entry.key))
        ..write('=')
        ..write(_gbkPercentEncode(entry.value));
    }
    return buffer.toString();
  }

  static String _gbkPercentEncode(String value) {
    final buffer = StringBuffer();
    for (final byte in gbk.encode(_dropUnencodable(value))) {
      if (byte == 0x20) {
        buffer.write('+');
      } else if (_isUnreservedAscii(byte)) {
        buffer.writeCharCode(byte);
      } else {
        buffer
          ..write('%')
          ..write(byte.toRadixString(16).toUpperCase().padLeft(2, '0'));
      }
    }
    return buffer.toString();
  }

  static bool _isUnreservedAscii(int byte) =>
      (byte >= 0x30 && byte <= 0x39) || // 0-9
      (byte >= 0x41 && byte <= 0x5A) || // A-Z
      (byte >= 0x61 && byte <= 0x7A) || // a-z
      byte == 0x2D || // -
      byte == 0x2E || // .
      byte == 0x5F || // _
      byte == 0x7E; // ~

  static String _dropUnencodable(String value) {
    if (_isGbkEncodable(value)) return value;
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final char = String.fromCharCode(rune);
      if (_isGbkEncodable(char)) buffer.write(char);
    }
    return buffer.toString();
  }

  static bool _isGbkEncodable(String value) {
    try {
      return !gbk
          .decode(gbk.encode(value), allowMalformed: true)
          .contains('\uFFFD');
    } catch (_) {
      return false;
    }
  }
}
