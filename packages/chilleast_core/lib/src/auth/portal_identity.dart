import 'package:html/parser.dart' as html_parser;
import 'package:meta/meta.dart';

/// Identity rendered by the authenticated fusion portal, not by a login form.
@immutable
class PortalIdentity {
  const PortalIdentity({
    required this.username,
    required this.realName,
    this.userId,
  });

  final String username;
  final String realName;
  final String? userId;

  PortalIdentity copyWith({
    String? username,
    String? realName,
    String? userId,
  }) {
    return PortalIdentity(
      username: username ?? this.username,
      realName: realName ?? this.realName,
      userId: userId ?? this.userId,
    );
  }

  /// Parses `div.infoTxt` from an authenticated portal HTML document.
  /// Returns `null` if the document contains a password input or lacks a unique
  /// identity block.
  static PortalIdentity? parse(String html) {
    final document = html_parser.parse(html);
    if (document.querySelector('input[type="password"]') != null) return null;
    final containers = document.querySelectorAll('div.infoTxt');
    if (containers.length != 1) return null;
    final info = containers.single;
    final realName = info.querySelector('em')?.text.trim() ?? '';
    final account = RegExp(r'(?:学工号|学号|工号)\s*[：:]\s*([A-Za-z0-9._@-]+)')
        .firstMatch(info.text)
        ?.group(1);
    if (realName.isEmpty || account == null || account.isEmpty) return null;
    return PortalIdentity(username: account, realName: realName);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PortalIdentity &&
          runtimeType == other.runtimeType &&
          username == other.username &&
          realName == other.realName &&
          userId == other.userId;

  @override
  int get hashCode => Object.hash(username, realName, userId);
}
