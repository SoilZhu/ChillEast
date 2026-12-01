import '../contracts/campus_exception.dart';
import '../models/cloudisk_models.dart';

/// Pure-Dart parser for `pan-yz.cldisk.com` home page HTML.
class CloudiskParser {
  CloudiskParser._();

  /// Parses session constants from the cloudisk home page HTML.
  ///
  /// Throws [SessionExpiredException] if required constants are missing.
  static CloudiskSession parseSession(String html) {
    String? pick(String name) {
      final hits = RegExp(
        '(?:(?:const|var)\\s+)?\\b$name\\s*=\\s*"([^"]*)"',
      ).allMatches(html);
      String? last;
      for (final m in hits) {
        final v = m.group(1);
        if (v != null && v.isNotEmpty) last = v;
      }
      return last;
    }

    final enc = pick('encstr');
    final root = pick('rootdir');
    final puid = pick('currentPuid');
    final token = pick('_token');
    if (enc == null || root == null || puid == null || token == null) {
      throw const SessionExpiredException('云盘会话失效，请重新登录');
    }
    return CloudiskSession(
      puid: puid,
      rootDirId: root,
      enc: enc,
      token: token,
    );
  }
}
