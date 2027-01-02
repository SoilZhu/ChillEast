import 'package:path/path.dart' as p;
import 'plugin_manifest.dart';

/// Security boundary checks for plugin network access, external schemes, and files.
abstract final class PluginSecurity {
  /// Returns true if [uri] is http/https and its host matches [allowedDomains].
  ///
  /// Matches exact hostnames or dot-bounded subdomains (e.g. allowing
  /// `example.com` permits `example.com` and `api.example.com`, but rejects
  /// `evil-example.com`).
  static bool isDomainAllowed(Uri uri, List<String> allowedDomains) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    final host = uri.host.trim().toLowerCase();
    if (host.isEmpty) return false;
    for (final raw in allowedDomains) {
      final allowed = raw.trim().toLowerCase();
      if (allowed.isEmpty) continue;
      if (host == allowed || host.endsWith('.$allowed')) {
        return true;
      }
    }
    return false;
  }

  /// Returns true if [uri]'s scheme is explicitly allowed by [allowedSchemes].
  static bool isSchemeAllowed(Uri uri, List<String> allowedSchemes) {
    final scheme = uri.scheme.trim().toLowerCase();
    if (scheme.isEmpty) return false;
    for (final raw in allowedSchemes) {
      if (raw.trim().toLowerCase() == scheme) return true;
    }
    return false;
  }

  /// Joins [relativePath] inside [rootDir] and guarantees the resolved path
  /// remains strictly within [rootDir].
  static String resolveSafeFilePath(String rootDir, String relativePath) {
    final safeRel = normalizeSafeRelativePath(relativePath);
    final normalizedRoot = p.normalize(p.absolute(rootDir));
    final resolved = p.normalize(p.join(normalizedRoot, safeRel));
    if (resolved == normalizedRoot ||
        !p.isWithin(normalizedRoot, resolved)) {
      throw PluginValidationException(
        'Resolved path escapes plugin sandbox: $relativePath',
      );
    }
    return resolved;
  }
}
