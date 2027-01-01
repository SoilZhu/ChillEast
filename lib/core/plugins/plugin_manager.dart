import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'plugin_http_proxy.dart';
import 'plugin_manifest.dart';
import 'plugin_registry_client.dart';
import 'plugin_security.dart';
import 'plugin_storage.dart';
import 'scan_router.dart';

/// Immutable state exposed by [PluginManager].
@immutable
class PluginManagerState {
  final List<InstalledPlugin> plugins;
  final bool isLoaded;
  final bool isCheckingUpdates;
  final String? lastError;

  const PluginManagerState({
    this.plugins = const [],
    this.isLoaded = false,
    this.isCheckingUpdates = false,
    this.lastError,
  });

  List<InstalledPlugin> get enabledPlugins =>
      plugins.where((p) => p.enabled).toList(growable: false);

  PluginManagerState copyWith({
    List<InstalledPlugin>? plugins,
    bool? isLoaded,
    bool? isCheckingUpdates,
    String? lastError,
    bool clearError = false,
  }) {
    return PluginManagerState(
      plugins: plugins ?? this.plugins,
      isLoaded: isLoaded ?? this.isLoaded,
      isCheckingUpdates: isCheckingUpdates ?? this.isCheckingUpdates,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Manages hot-pluggable plugin installation, enabling/disabling, and removal.
class PluginManager extends StateNotifier<PluginManagerState> {
  static const int maxExtractedBytes = 20 * 1024 * 1024;
  static const String _indexFileName = 'plugins_index.json';
  static const String _lastUpdateCheckKey = 'plugin_last_update_check_ms';
  static const Duration autoUpdateInterval = Duration(hours: 24);

  final Future<Directory> Function() _resolveBaseDir;
  final PluginStorage storage;
  final PluginHttpProxy httpProxy;
  final PluginRegistryClient registryClient;

  PluginManager({
    Future<Directory> Function()? resolveBaseDir,
    PluginStorage? storage,
    PluginHttpProxy? httpProxy,
    PluginRegistryClient? registryClient,
  })  : _resolveBaseDir = resolveBaseDir ?? _defaultBaseDir,
        storage = storage ?? PluginStorage(),
        httpProxy = httpProxy ?? PluginHttpProxy(),
        registryClient = registryClient ?? PluginRegistryClient(),
        super(const PluginManagerState());

  static Future<Directory> _defaultBaseDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'plugins'));
  }

  Future<File> _indexFile() async {
    final base = await _resolveBaseDir();
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    return File(p.join(base.path, _indexFileName));
  }

  Future<void> load() async {
    try {
      final file = await _indexFile();
      if (!await file.exists()) {
        state = const PluginManagerState(isLoaded: true);
        return;
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      final list = <InstalledPlugin>[];
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) {
            try {
              final plugin = InstalledPlugin.fromJson(
                Map<String, dynamic>.from(item),
              );
              if (await Directory(plugin.installDir).exists()) {
                list.add(plugin);
              }
            } catch (_) {
              // Skip corrupted entries so a broken plugin never breaks startup.
            }
          }
        }
      }
      state = PluginManagerState(plugins: list, isLoaded: true);
    } catch (e) {
      state = PluginManagerState(
        plugins: const [],
        isLoaded: true,
        lastError: e.toString(),
      );
    }
  }

  Future<void> _saveIndex(List<InstalledPlugin> plugins) async {
    final file = await _indexFile();
    await file.writeAsString(
      jsonEncode(plugins.map((e) => e.toJson()).toList()),
    );
  }

  Future<InstalledPlugin> installFromFile(File file) async {
    final bytes = await file.readAsBytes();
    return installFromArchiveBytes(bytes);
  }

  /// Extracts, validates, and atomically installs a `.ceplug` / `.zip` archive.
  ///
  /// When updating an existing plugin, preserves its `enabled` state and
  /// isolated KV storage data.
  Future<InstalledPlugin> installFromArchiveBytes(
    Uint8List bytes, {
    String? sourceRepo,
  }) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? manifestEntry;
    final filesToExtract = <({String relativePath, Uint8List data})>[];
    var totalBytes = 0;

    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final normalized = normalizeSafeRelativePath(
        entry.name,
        fieldName: 'archive entry',
      );
      final content = entry.readBytes();
      if (content == null) continue;
      totalBytes += content.length;
      if (totalBytes > maxExtractedBytes) {
        throw const PluginValidationException(
          'Plugin archive exceeds maximum extracted size (20 MB)',
        );
      }
      if (normalized == 'manifest.json') {
        manifestEntry = entry;
      }
      filesToExtract.add((relativePath: normalized, data: content));
    }

    if (manifestEntry == null) {
      throw const PluginValidationException(
        'Missing manifest.json at archive root',
      );
    }

    final manifestBytes = manifestEntry.readBytes();
    if (manifestBytes == null) {
      throw const PluginValidationException('Unable to read manifest.json');
    }

    final Map<String, dynamic> manifestMap;
    try {
      final decoded = jsonDecode(utf8.decode(manifestBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const PluginValidationException(
          'manifest.json must be a JSON object',
        );
      }
      manifestMap = decoded;
    } on FormatException catch (e) {
      throw PluginValidationException('Invalid manifest.json JSON: ${e.message}');
    }

    final manifest = PluginManifest.fromJson(manifestMap);

    final hasEntry =
        filesToExtract.any((f) => f.relativePath == manifest.entry);
    if (!hasEntry) {
      throw PluginValidationException(
        'Entry file "${manifest.entry}" not found in archive',
      );
    }

    final baseDir = await _resolveBaseDir();
    if (!await baseDir.exists()) {
      await baseDir.create(recursive: true);
    }
    final targetDir = Directory(p.join(baseDir.path, manifest.id));
    final stagingDir = Directory(
      p.join(baseDir.path, '.staging_${manifest.id}_${DateTime.now().microsecondsSinceEpoch}'),
    );

    try {
      await stagingDir.create(recursive: true);
      for (final file in filesToExtract) {
        final destPath = PluginSecurity.resolveSafeFilePath(
          stagingDir.path,
          file.relativePath,
        );
        final outFile = File(destPath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.data, flush: true);
      }
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      await stagingDir.rename(targetDir.path);
    } catch (_) {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
      rethrow;
    }

    final previous = findById(manifest.id);
    final installed = InstalledPlugin(
      manifest: manifest,
      installDir: targetDir.path,
      enabled: previous?.enabled ?? true,
      installedAt: DateTime.now(),
      sourceRepo: sourceRepo ?? previous?.sourceRepo ?? manifest.repo,
    );

    final nextList = [
      ...state.plugins.where((p) => p.manifest.id != manifest.id),
      installed,
    ];
    await _saveIndex(nextList);
    state = state.copyWith(plugins: nextList, isLoaded: true, clearError: true);
    return installed;
  }

  /// Downloads and installs a plugin from a resolved GitHub release.
  Future<InstalledPlugin> installFromRemoteRelease(
    RemotePluginRelease release,
  ) async {
    final bytes = await registryClient.downloadArchiveBytes(release.downloadUrl);
    return installFromArchiveBytes(bytes, sourceRepo: release.repo);
  }

  /// Checks installed plugins with a GitHub repo for newer releases and
  /// automatically updates them in place (preserving plugin KV data).
  ///
  /// Runs at most once every 24 hours unless [force] is true.
  /// Returns the list of plugins that were updated.
  Future<List<InstalledPlugin>> checkAndAutoUpdate({bool force = false}) async {
    if (state.isCheckingUpdates) return const [];
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastCheckMs = prefs.getInt(_lastUpdateCheckKey) ?? 0;
    if (!force &&
        lastCheckMs > 0 &&
        nowMs - lastCheckMs < autoUpdateInterval.inMilliseconds) {
      return const [];
    }

    final candidates = state.plugins
        .where((p) => p.effectiveRepo != null && p.effectiveRepo!.isNotEmpty)
        .toList();
    if (candidates.isEmpty) {
      await prefs.setInt(_lastUpdateCheckKey, nowMs);
      return const [];
    }

    state = state.copyWith(isCheckingUpdates: true);
    final updated = <InstalledPlugin>[];
    try {
      await prefs.setInt(_lastUpdateCheckKey, nowMs);
      for (final plugin in candidates) {
        final repo = plugin.effectiveRepo!;
        try {
          final latest = await registryClient.fetchLatestRelease(repo);
          if (latest == null) continue;
          if (comparePluginVersions(latest.version, plugin.manifest.version) > 0) {
            final next = await installFromRemoteRelease(latest);
            updated.add(next);
          }
        } catch (_) {
          // Skip individual repo failures so other plugins still update.
        }
      }
    } finally {
      if (mounted) {
        state = state.copyWith(isCheckingUpdates: false);
      }
    }
    return updated;
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    final nextList = state.plugins
        .map(
          (plugin) => plugin.manifest.id == pluginId
              ? plugin.copyWith(enabled: enabled)
              : plugin,
        )
        .toList();
    await _saveIndex(nextList);
    state = state.copyWith(plugins: nextList, clearError: true);
  }

  /// Uninstalls a plugin: removes its files, index entry, and isolated KV data.
  Future<void> uninstall(String pluginId) async {
    final target = state.plugins
        .where((p) => p.manifest.id == pluginId)
        .firstOrNull;
    if (target != null) {
      final dir = Directory(target.installDir);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
    await storage.clearPlugin(pluginId);
    final nextList =
        state.plugins.where((p) => p.manifest.id != pluginId).toList();
    await _saveIndex(nextList);
    state = state.copyWith(plugins: nextList, clearError: true);
  }

  ScanRouter buildScanRouter({
    List<BuiltinScanHandler> builtinHandlers = const [],
  }) {
    return ScanRouter(
      builtinHandlers: builtinHandlers,
      enabledPlugins: state.enabledPlugins,
    );
  }

  InstalledPlugin? findById(String pluginId) {
    for (final plugin in state.plugins) {
      if (plugin.manifest.id == pluginId) return plugin;
    }
    return null;
  }
}

/// Global Riverpod provider for hot-pluggable plugin management.
final pluginManagerProvider =
    StateNotifierProvider<PluginManager, PluginManagerState>((ref) {
  final manager = PluginManager();
  manager.load().then((_) {
    manager.checkAndAutoUpdate();
  });
  return manager;
});

/// Derived [ScanRouter] that automatically updates as plugins are installed/toggled.
final scanRouterProvider = Provider<ScanRouter>((ref) {
  final pluginState = ref.watch(pluginManagerProvider);
  return ScanRouter(
    builtinHandlers: const [HotWaterScanHandler()],
    enabledPlugins: pluginState.enabledPlugins,
  );
});

/// Entry registered by an enabled plugin for display in the host UI.
@immutable
class RegisteredPluginEntry {
  final InstalledPlugin plugin;
  final PluginEntry entry;

  const RegisteredPluginEntry({
    required this.plugin,
    required this.entry,
  });
}

/// Enabled plugin entries targeting the Functions screen (`location: "functions"`).
final pluginFunctionEntriesProvider = Provider<List<RegisteredPluginEntry>>((ref) {
  final pluginState = ref.watch(pluginManagerProvider);
  final result = <RegisteredPluginEntry>[];
  for (final plugin in pluginState.enabledPlugins) {
    for (final entry in plugin.manifest.entries) {
      if (entry.location == PluginEntry.locationFunctions) {
        result.add(RegisteredPluginEntry(plugin: plugin, entry: entry));
      }
    }
  }
  return result;
});
