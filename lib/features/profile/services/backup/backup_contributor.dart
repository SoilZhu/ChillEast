import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/secure_storage_helper.dart';

/// Shared runtime dependencies passed to every [BackupContributor] during
/// backup export and restore.
class BackupContext {
  BackupContext({
    required this.prefs,
    SecureStorageHelper? secureStorage,
  }) : secureStorage = secureStorage ?? SecureStorageHelper();

  final SharedPreferences prefs;
  final SecureStorageHelper secureStorage;
}

/// Extensible plugin contract for a domain that participates in backup export,
/// restore, and unknown-field passthrough ("暗盒").
abstract class BackupContributor {
  const BackupContributor();

  /// Unique identifier for diagnostics/ordering.
  String get id;

  /// Top-level keys owned under `backup['settings']`.
  Set<String> get knownSettingsKeys => const {};

  /// Keys under `backup['settings']` whose nested sub-maps handle their own
  /// unknown-field extraction/merging instead of flat replacement.
  Set<String> get nestedUnknownSettingsKeys => const {};

  /// Top-level keys owned under `backup['localData']`.
  Set<String> get knownLocalDataKeys => const {};

  /// Writes this contributor's entries into [settings].
  Future<void> exportSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {}

  /// Writes this contributor's entries into [localData].
  Future<void> exportLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {}

  /// Applies entries from [settings] onto local storage.
  Future<void> importSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {}

  /// Applies entries from [localData] onto local storage.
  Future<void> importLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {}

  /// Extracts unknown sub-fields from nested structures inside [rawSettings]
  /// into [unknownSettings].
  void extractUnknownSettings(
    Map<dynamic, dynamic> rawSettings,
    Map<String, dynamic> unknownSettings,
  ) {}

  /// Merges nested unknown sub-fields from [unknownSettings] back into
  /// [baseSettings].
  void mergeUnknownSettings(
    Map<String, dynamic> baseSettings,
    Map<dynamic, dynamic> unknownSettings,
  ) {}
}
