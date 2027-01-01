import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Repository discovered from GitHub topic `ceplug`.
@immutable
class RemotePluginRepo {
  final String fullName;
  final String name;
  final String description;
  final int stars;
  final String htmlUrl;
  final DateTime? updatedAt;

  const RemotePluginRepo({
    required this.fullName,
    required this.name,
    required this.description,
    required this.stars,
    required this.htmlUrl,
    this.updatedAt,
  });

  factory RemotePluginRepo.fromJson(Map<String, dynamic> json) {
    return RemotePluginRepo(
      fullName: (json['full_name'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      stars: (json['stargazers_count'] as int?) ?? 0,
      htmlUrl: (json['html_url'] as String? ?? '').trim(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        'full_name': fullName,
        'name': name,
        'description': description,
        'stargazers_count': stars,
        'html_url': htmlUrl,
        if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      };
}

/// Latest GitHub release package for a plugin repository.
@immutable
class RemotePluginRelease {
  final String repo;
  final String tagName;
  final String version;
  final String downloadUrl;
  final String assetName;
  final String htmlUrl;

  const RemotePluginRelease({
    required this.repo,
    required this.tagName,
    required this.version,
    required this.downloadUrl,
    required this.assetName,
    required this.htmlUrl,
  });
}

/// Compares two semantic version strings (e.g. `v1.2.0` vs `1.1.9`).
/// Returns `> 0` if [a] is newer than [b], `0` if equal, `< 0` if older.
int comparePluginVersions(String a, String b) {
  List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('-').first;
    final parts = cleaned.split('.');
    return [
      for (var i = 0; i < 3; i++)
        i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    ];
  }

  final pa = parse(a);
  final pb = parse(b);
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
  }
  return 0;
}

/// Client for discovering and downloading `.ceplug` plugins from GitHub.
///
/// Uses an isolated bare [Dio] instance that never attaches campus sessions.
class PluginRegistryClient {
  static const String topic = 'ceplug';
  static const String _topicCacheKey = 'plugin_topic_cache_json';
  static const String _topicCacheTimeKey = 'plugin_topic_cache_ms';
  static const Duration topicCacheTtl = Duration(minutes: 30);

  final Dio _dio;

  PluginRegistryClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                headers: const {
                  'Accept': 'application/vnd.github+json',
                },
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
              ),
            );

  /// Fetches repositories tagged with `topic:ceplug` from GitHub Search API.
  Future<List<RemotePluginRepo>> fetchTopicRepos({
    bool forceRefresh = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!forceRefresh) {
      final cachedAt = prefs.getInt(_topicCacheTimeKey) ?? 0;
      final cachedJson = prefs.getString(_topicCacheKey);
      final age = DateTime.now().millisecondsSinceEpoch - cachedAt;
      if (cachedJson != null && age >= 0 && age < topicCacheTtl.inMilliseconds) {
        try {
          final decoded = jsonDecode(cachedJson);
          if (decoded is List) {
            return decoded
                .whereType<Map>()
                .map((m) => RemotePluginRepo.fromJson(Map<String, dynamic>.from(m)))
                .where((r) => r.fullName.contains('/'))
                .toList();
          }
        } catch (_) {}
      }
    }

    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/search/repositories',
      queryParameters: const {
        'q': 'topic:$topic',
        'sort': 'stars',
        'per_page': 30,
      },
    );
    final items = response.data?['items'];
    if (items is! List) return const [];
    final repos = items
        .whereType<Map>()
        .map((m) => RemotePluginRepo.fromJson(Map<String, dynamic>.from(m)))
        .where((r) => r.fullName.contains('/'))
        .toList();

    await prefs.setString(
      _topicCacheKey,
      jsonEncode(repos.map((r) => r.toJson()).toList()),
    );
    await prefs.setInt(
      _topicCacheTimeKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    return repos;
  }

  /// Fetches the latest release containing a `.ceplug` (or fallback `.zip`) asset.
  Future<RemotePluginRelease?> fetchLatestRelease(String repo) async {
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/$repo/releases/latest',
    );
    final data = response.data;
    if (data == null) return null;
    final tagName = (data['tag_name'] as String? ?? '').trim();
    final htmlUrl = (data['html_url'] as String? ?? '').trim();
    final assets = data['assets'];
    if (assets is! List) return null;

    Map<String, dynamic>? picked;
    for (final raw in assets) {
      if (raw is! Map) continue;
      final name = (raw['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.ceplug')) {
        picked = Map<String, dynamic>.from(raw);
        break;
      }
    }
    if (picked == null) {
      for (final raw in assets) {
        if (raw is! Map) continue;
        final name = (raw['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('.zip')) {
          picked = Map<String, dynamic>.from(raw);
          break;
        }
      }
    }
    if (picked == null) return null;
    final url = (picked['browser_download_url'] as String? ?? '').trim();
    final name = (picked['name'] as String? ?? '').trim();
    if (url.isEmpty) return null;

    return RemotePluginRelease(
      repo: repo,
      tagName: tagName,
      version: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
      downloadUrl: url,
      assetName: name,
      htmlUrl: htmlUrl,
    );
  }

  Future<Uint8List> downloadArchiveBytes(String downloadUrl) async {
    final response = await _dio.get<List<int>>(
      downloadUrl,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 45),
      ),
    );
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw StateError('Downloaded plugin archive is empty');
    }
    return Uint8List.fromList(data);
  }
}
