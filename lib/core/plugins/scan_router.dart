import 'package:flutter/foundation.dart';
import 'plugin_manifest.dart';

/// Payload passed to a plugin or built-in handler when triggered via scan.
@immutable
class ScanPayload {
  final String raw;
  final String ruleId;
  final List<String> groups;

  const ScanPayload({
    required this.raw,
    required this.ruleId,
    this.groups = const <String>[],
  });

  Map<String, dynamic> toJson() => {
        'raw': raw,
        'ruleId': ruleId,
        'groups': groups,
      };
}

/// A matched target returned by [ScanRouter.resolve].
@immutable
class ScanMatch {
  final String targetId;
  final String label;
  final String? pluginId;
  final String? pluginName;
  final int priority;
  final ScanPayload payload;
  final InstalledPlugin? plugin;

  const ScanMatch({
    required this.targetId,
    required this.label,
    required this.priority,
    required this.payload,
    this.pluginId,
    this.pluginName,
    this.plugin,
  });

  bool get isPlugin => plugin != null;
}

/// Optional interface for built-in scan handlers registered alongside plugins.
abstract class BuiltinScanHandler {
  String get id;
  String get label;
  int get priority;

  ScanPayload? tryMatch(String raw);
}

/// Built-in scan handler for dormitory hot-water valve QR codes.
///
/// Matches either a URL containing a 6-digit `poscode` query parameter or a
/// standalone 6-digit numeric device code.
class HotWaterScanHandler implements BuiltinScanHandler {
  static const String handlerId = 'hot_water';
  static const String targetId = 'builtin:$handlerId';
  static final RegExp _sixDigits = RegExp(r'^\d{6}$');

  const HotWaterScanHandler();

  @override
  String get id => handlerId;

  @override
  String get label => '宿舍热水';

  @override
  int get priority => 50;

  @override
  ScanPayload? tryMatch(String raw) {
    final code = extractPoscode(raw);
    if (code == null) return null;
    return ScanPayload(
      raw: raw,
      ruleId: 'poscode',
      groups: [code],
    );
  }

  static String? extractPoscode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    final queryCode = uri?.queryParameters['poscode']?.trim();
    if (queryCode != null && _sixDigits.hasMatch(queryCode)) {
      return queryCode;
    }
    if (_sixDigits.hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }
}

/// Central QR/barcode intent router combining built-in handlers and enabled plugins.
class ScanRouter {
  final List<BuiltinScanHandler> _builtinHandlers;
  final List<InstalledPlugin> _enabledPlugins;

  ScanRouter({
    List<BuiltinScanHandler> builtinHandlers = const [],
    List<InstalledPlugin> enabledPlugins = const [],
  })  : _builtinHandlers = List.unmodifiable(builtinHandlers),
        _enabledPlugins = List.unmodifiable(enabledPlugins);

  /// Evaluates [raw] against all registered handlers and enabled plugin rules.
  /// Results are sorted by descending [ScanMatch.priority].
  List<ScanMatch> resolve(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];

    final matches = <ScanMatch>[];

    for (final handler in _builtinHandlers) {
      final payload = handler.tryMatch(trimmed);
      if (payload != null) {
        matches.add(
          ScanMatch(
            targetId: 'builtin:${handler.id}',
            label: handler.label,
            priority: handler.priority,
            payload: payload,
          ),
        );
      }
    }

    for (final plugin in _enabledPlugins) {
      if (!plugin.enabled) continue;
      for (final rule in plugin.manifest.scanRules) {
        final groups = rule.matchGroups(trimmed);
        if (groups != null) {
          matches.add(
            ScanMatch(
              targetId: 'plugin:${plugin.manifest.id}:${rule.id}',
              label: rule.label,
              pluginId: plugin.manifest.id,
              pluginName: plugin.manifest.name,
              priority: rule.priority,
              payload: ScanPayload(
                raw: trimmed,
                ruleId: rule.id,
                groups: groups,
              ),
              plugin: plugin,
            ),
          );
        }
      }
    }

    matches.sort((a, b) => b.priority.compareTo(a.priority));
    return matches;
  }
}
