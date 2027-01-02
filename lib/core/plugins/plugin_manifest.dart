import 'package:flutter/foundation.dart';

part 'plugin_manifest_models.dart';

/// Supported host capability permissions for hot-pluggable plugins.
enum PluginPermission {
  storage('storage'),
  http('http'),
  externalLaunch('external_launch'),
  ble('ble'),
  notify('notify');

  final String value;
  const PluginPermission(this.value);

  static PluginPermission? tryParse(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final permission in PluginPermission.values) {
      if (permission.value == normalized) return permission;
    }
    return null;
  }
}

/// Exception thrown when a plugin package or manifest fails validation.
class PluginValidationException implements Exception {
  final String message;
  const PluginValidationException(this.message);

  @override
  String toString() => 'PluginValidationException: $message';
}

/// Validated metadata for a `.ceplug` / `.zip` plugin package (Manifest v1).
@immutable
class PluginManifest {
  static const int supportedManifestVersion = 1;
  static final RegExp _idPattern = RegExp(r'^[a-z0-9][a-z0-9._-]{2,63}$');
  static final RegExp _schemePattern = RegExp(r'^[a-z][a-z0-9+.-]*$');

  final int manifestVersion;
  final String id;
  final String name;
  final String version;
  final String description;
  final String author;
  final String? minAppVersion;
  final String entry;
  final String ui;
  final String? icon;
  final String? repo;
  final Set<PluginPermission> permissions;
  final List<String> allowedDomains;
  final List<String> allowedSchemes;
  final List<String> allowedBleServices;
  final List<PluginScanRule> scanRules;
  final List<PluginEntry> entries;

  const PluginManifest({
    required this.manifestVersion,
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.author,
    this.minAppVersion,
    required this.entry,
    this.ui = 'h5',
    this.icon,
    this.repo,
    required this.permissions,
    required this.allowedDomains,
    required this.allowedSchemes,
    this.allowedBleServices = const [],
    required this.scanRules,
    this.entries = const [],
  });

  factory PluginManifest.fromJson(Map<String, dynamic> json) {
    final manifestVersion = json['manifestVersion'] is int
        ? json['manifestVersion'] as int
        : supportedManifestVersion;
    if (manifestVersion != supportedManifestVersion) {
      throw PluginValidationException(
        'Unsupported manifestVersion: $manifestVersion (expected $supportedManifestVersion)',
      );
    }

    final id = _requireNonEmptyString(json['id'], 'id');
    if (!_idPattern.hasMatch(id)) {
      throw PluginValidationException(
        'Invalid plugin id "$id": expected 3-64 chars of [a-z0-9._-]',
      );
    }

    final name = _requireNonEmptyString(json['name'], 'name');
    if (name.length > 40) {
      throw const PluginValidationException('Plugin name exceeds 40 characters');
    }

    final version = _requireNonEmptyString(json['version'], 'version');
    final description =
        json['description'] is String ? (json['description'] as String).trim() : '';
    final author =
        json['author'] is String ? (json['author'] as String).trim() : '';
    final minAppVersion = json['minAppVersion'] is String &&
            (json['minAppVersion'] as String).trim().isNotEmpty
        ? (json['minAppVersion'] as String).trim()
        : null;

    final entry = normalizeSafeRelativePath(
      _requireNonEmptyString(json['entry'], 'entry'),
      fieldName: 'entry',
    );

    final rawUi = json['ui'];
    final ui = rawUi is String && rawUi.trim().toLowerCase() == 'xml'
        ? 'xml'
        : 'h5';

    String? icon;
    if (json['icon'] is String && (json['icon'] as String).trim().isNotEmpty) {
      icon = normalizeSafeRelativePath(
        json['icon'] as String,
        fieldName: 'icon',
      );
    }

    String? repo;
    if (json['repo'] is String && (json['repo'] as String).trim().isNotEmpty) {
      final candidate = (json['repo'] as String).trim();
      if (RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$').hasMatch(candidate)) {
        repo = candidate;
      }
    }

    final permissions = <PluginPermission>{};
    final rawPermissions = json['permissions'];
    if (rawPermissions is List) {
      for (final item in rawPermissions) {
        if (item is! String) continue;
        final parsed = PluginPermission.tryParse(item);
        if (parsed != null) permissions.add(parsed);
      }
    }

    final allowedDomains = <String>[];
    final rawDomains = json['allowedDomains'];
    if (rawDomains is List) {
      for (final item in rawDomains) {
        if (item is! String) continue;
        final domain = item.trim().toLowerCase();
        if (domain.isNotEmpty && !domain.contains('/') && !domain.contains(' ')) {
          if (!allowedDomains.contains(domain)) allowedDomains.add(domain);
        }
      }
    }

    final allowedSchemes = <String>[];
    final rawSchemes = json['allowedSchemes'];
    if (rawSchemes is List) {
      for (final item in rawSchemes) {
        if (item is! String) continue;
        final scheme = item.trim().toLowerCase();
        if (_schemePattern.hasMatch(scheme)) {
          if (!allowedSchemes.contains(scheme)) allowedSchemes.add(scheme);
        }
      }
    }

    final allowedBleServices = <String>[];
    final rawBleServices = json['allowedBleServices'];
    if (rawBleServices is List) {
      for (final item in rawBleServices) {
        if (item is! String) continue;
        final uuid = item.trim().toLowerCase();
        if (uuid.isNotEmpty && !allowedBleServices.contains(uuid)) {
          allowedBleServices.add(uuid);
        }
      }
    }

    final scanRules = <PluginScanRule>[];
    final rawRules = json['scanRules'];
    final seenRuleIds = <String>{};
    if (rawRules is List) {
      for (final item in rawRules) {
        if (item is! Map<String, dynamic>) {
          throw const PluginValidationException(
            'Each entry in scanRules must be a JSON object',
          );
        }
        final rule = PluginScanRule.fromJson(item);
        if (!seenRuleIds.add(rule.id)) {
          throw PluginValidationException('Duplicate scanRule id: ${rule.id}');
        }
        scanRules.add(rule);
      }
    }

    final entries = <PluginEntry>[];
    final rawEntries = json['entries'];
    final seenEntryIds = <String>{};
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is! Map<String, dynamic>) {
          throw const PluginValidationException(
            'Each entry in entries must be a JSON object',
          );
        }
        final entryItem = PluginEntry.fromJson(item);
        if (!seenEntryIds.add(entryItem.id)) {
          throw PluginValidationException('Duplicate entry id: ${entryItem.id}');
        }
        entries.add(entryItem);
      }
    }

    return PluginManifest(
      manifestVersion: manifestVersion,
      id: id,
      name: name,
      version: version,
      description: description,
      author: author,
      minAppVersion: minAppVersion,
      entry: entry,
      ui: ui,
      icon: icon,
      repo: repo,
      permissions: Set.unmodifiable(permissions),
      allowedDomains: List.unmodifiable(allowedDomains),
      allowedSchemes: List.unmodifiable(allowedSchemes),
      allowedBleServices: List.unmodifiable(allowedBleServices),
      scanRules: List.unmodifiable(scanRules),
      entries: List.unmodifiable(entries),
    );
  }

  bool hasPermission(PluginPermission permission) =>
      permissions.contains(permission);

  Map<String, dynamic> toJson() => {
        'manifestVersion': manifestVersion,
        'id': id,
        'name': name,
        'version': version,
        'description': description,
        'author': author,
        if (minAppVersion != null) 'minAppVersion': minAppVersion,
        'entry': entry,
        if (ui != 'h5') 'ui': ui,
        if (icon != null) 'icon': icon,
        if (repo != null) 'repo': repo,
        'permissions': permissions.map((e) => e.value).toList(),
        'allowedDomains': allowedDomains,
        'allowedSchemes': allowedSchemes,
        if (allowedBleServices.isNotEmpty)
          'allowedBleServices': allowedBleServices,
        'scanRules': scanRules.map((e) => e.toJson()).toList(),
        'entries': entries.map((e) => e.toJson()).toList(),
      };
}

/// Validates and normalizes a relative path inside a plugin archive or folder.
/// Throws [PluginValidationException] if it attempts absolute or parent traversal.
String normalizeSafeRelativePath(
  String rawPath, {
  String fieldName = 'path',
}) {
  final cleaned = rawPath.trim();
  if (cleaned.isEmpty) {
    throw PluginValidationException('$fieldName must not be empty');
  }
  if (cleaned.startsWith('/') ||
      cleaned.startsWith('\\') ||
      cleaned.contains('\\') ||
      cleaned.contains('\x00') ||
      RegExp(r'^[A-Za-z]:').hasMatch(cleaned)) {
    throw PluginValidationException('Unsafe path in $fieldName: $rawPath');
  }
  final segments = cleaned.split('/').where((s) => s.isNotEmpty && s != '.');
  final normalized = <String>[];
  for (final seg in segments) {
    if (seg == '..') {
      throw PluginValidationException(
        'Parent traversal not allowed in $fieldName: $rawPath',
      );
    }
    normalized.add(seg);
  }
  if (normalized.isEmpty) {
    throw PluginValidationException('Invalid path in $fieldName: $rawPath');
  }
  return normalized.join('/');
}

String _requireNonEmptyString(dynamic value, String fieldName) {
  if (value is! String || value.trim().isEmpty) {
    throw PluginValidationException('$fieldName must be a non-empty string');
  }
  return value.trim();
}

/// Represents a plugin currently installed in the local sandbox directory.
@immutable
class InstalledPlugin {
  final PluginManifest manifest;
  final String installDir;
  final bool enabled;
  final DateTime installedAt;
  final String? sourceRepo;

  const InstalledPlugin({
    required this.manifest,
    required this.installDir,
    required this.enabled,
    required this.installedAt,
    this.sourceRepo,
  });

  /// Effective GitHub repository (`owner/repo`) used for auto-update checks.
  String? get effectiveRepo => sourceRepo ?? manifest.repo;

  InstalledPlugin copyWith({
    PluginManifest? manifest,
    String? installDir,
    bool? enabled,
    DateTime? installedAt,
    String? sourceRepo,
  }) {
    return InstalledPlugin(
      manifest: manifest ?? this.manifest,
      installDir: installDir ?? this.installDir,
      enabled: enabled ?? this.enabled,
      installedAt: installedAt ?? this.installedAt,
      sourceRepo: sourceRepo ?? this.sourceRepo,
    );
  }

  Map<String, dynamic> toJson() => {
        'manifest': manifest.toJson(),
        'installDir': installDir,
        'enabled': enabled,
        'installedAt': installedAt.toIso8601String(),
        if (sourceRepo != null) 'sourceRepo': sourceRepo,
      };

  factory InstalledPlugin.fromJson(Map<String, dynamic> json) {
    return InstalledPlugin(
      manifest: PluginManifest.fromJson(
        Map<String, dynamic>.from(json['manifest'] as Map),
      ),
      installDir: json['installDir'] as String,
      enabled: (json['enabled'] as bool?) ?? true,
      installedAt: DateTime.tryParse(json['installedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      sourceRepo: json['sourceRepo'] as String?,
    );
  }
}
