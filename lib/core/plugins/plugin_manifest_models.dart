part of 'plugin_manifest.dart';

/// Declarative QR/barcode matching rule contributed by a plugin.
@immutable
class PluginScanRule {
  final String id;
  final String label;
  final int priority;
  final String? prefix;
  final String? pattern;
  final RegExp? _compiledPattern;

  const PluginScanRule._({
    required this.id,
    required this.label,
    required this.priority,
    this.prefix,
    this.pattern,
    RegExp? compiledPattern,
  }) : _compiledPattern = compiledPattern;

  factory PluginScanRule.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json['id'], 'scanRules[].id');
    final label = _requireNonEmptyString(json['label'], 'scanRules[].label');
    final priority = json['priority'] is int ? json['priority'] as int : 0;

    final rawPrefix = json['prefix'];
    final prefix = rawPrefix is String && rawPrefix.isNotEmpty
        ? rawPrefix
        : null;

    final rawPattern = json['pattern'];
    String? pattern;
    RegExp? compiledPattern;
    if (rawPattern is String && rawPattern.isNotEmpty) {
      if (rawPattern.length > 256) {
        throw PluginValidationException(
          'scanRules[$id].pattern exceeds 256 characters',
        );
      }
      try {
        compiledPattern = RegExp(rawPattern);
        pattern = rawPattern;
      } on FormatException catch (e) {
        throw PluginValidationException(
          'scanRules[$id].pattern is not a valid regex: ${e.message}',
        );
      }
    }

    if (prefix == null && pattern == null) {
      throw PluginValidationException(
        'scanRules[$id] must specify at least prefix or pattern',
      );
    }

    return PluginScanRule._(
      id: id,
      label: label,
      priority: priority,
      prefix: prefix,
      pattern: pattern,
      compiledPattern: compiledPattern,
    );
  }

  /// Matches [raw] against this rule. Returns capture groups if matched, else null.
  List<String>? matchGroups(String raw) {
    if (prefix != null && !raw.startsWith(prefix!)) {
      return null;
    }
    final regExp = _compiledPattern;
    if (regExp == null) {
      return const <String>[];
    }
    final match = regExp.firstMatch(raw);
    if (match == null) return null;
    final groups = <String>[];
    for (var i = 1; i <= match.groupCount; i++) {
      groups.add(match.group(i) ?? '');
    }
    return groups;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'priority': priority,
        if (prefix != null) 'prefix': prefix,
        if (pattern != null) 'pattern': pattern,
      };
}

/// Declarative entry point registered by a plugin (e.g. in the Functions screen).
@immutable
class PluginEntry {
  static const String locationFunctions = 'functions';
  static const String idPrefix = 'plugin:';

  final String id;
  final String title;
  final String location;
  final String? icon;

  const PluginEntry({
    required this.id,
    required this.title,
    this.location = locationFunctions,
    this.icon,
  });

  /// Stable global action ID shared by Functions, Home quick actions, Appearance,
  /// and desktop widgets.
  static String fullActionId(String pluginId, String entryId) =>
      '$idPrefix$pluginId:$entryId';

  /// Parses a global action ID (`plugin:<pluginId>:<entryId>`).
  /// Returns null if [actionId] is not a valid plugin entry ID.
  static ({String pluginId, String entryId})? parseActionId(String actionId) {
    if (!actionId.startsWith(idPrefix)) return null;
    final rest = actionId.substring(idPrefix.length);
    final sep = rest.indexOf(':');
    if (sep <= 0 || sep >= rest.length - 1) return null;
    return (
      pluginId: rest.substring(0, sep),
      entryId: rest.substring(sep + 1),
    );
  }

  /// Resolves a plugin icon key to a fallback emoji for compact widgets.
  static String emojiForIcon(String? iconName) {
    switch (iconName) {
      case 'local_laundry_service':
        return '🧺';
      case 'water_drop':
        return '💧';
      case 'bolt':
        return '⚡';
      case 'qr_code_scanner':
        return '📷';
      case 'build':
        return '🛠️';
      case 'shopping_bag':
        return '🛍️';
      case 'apps':
        return '📦';
      default:
        return '🧩';
    }
  }

  factory PluginEntry.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json['id'], 'entries[].id');
    final title = _requireNonEmptyString(json['title'], 'entries[].title');
    final rawLocation = json['location'];
    final location = rawLocation is String && rawLocation.trim().isNotEmpty
        ? rawLocation.trim().toLowerCase()
        : locationFunctions;
    final rawIcon = json['icon'];
    final icon = rawIcon is String && rawIcon.trim().isNotEmpty
        ? rawIcon.trim().toLowerCase()
        : null;
    return PluginEntry(
      id: id,
      title: title,
      location: location,
      icon: icon,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'location': location,
        if (icon != null) 'icon': icon,
      };
}
