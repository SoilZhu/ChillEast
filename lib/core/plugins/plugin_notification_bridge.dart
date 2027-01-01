import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'plugin_http_proxy.dart';
import 'plugin_manifest.dart';
import 'plugin_security.dart';

/// Exception thrown when a plugin notification request violates host policy.
class PluginNotifyException implements Exception {
  final String message;
  const PluginNotifyException(this.message);

  @override
  String toString() => 'PluginNotifyException: $message';
}

/// Declarative notification bridge with optional background-safe HTTP action.
///
/// Plugins register a notification containing a pre-declared [actionHttp]
/// request (validated against `allowedDomains`). When the user taps the
/// notification action button, the host executes the request directly without
/// needing the plugin WebView to stay alive.
class PluginNotificationBridge {
  static const String payloadPrefix = 'ceplug_notify:';
  static const String actionId = 'ceplug_action';
  static const String _storagePrefix = 'plugin_notify_action:';
  static const String _channelId = 'chilleast_plugin_actions';
  static const String _channelName = '插件快捷操作';

  final FlutterLocalNotificationsPlugin _plugin;

  PluginNotificationBridge({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Deterministic non-negative Android notification ID scoped by plugin + id.
  static int notificationIdFor(String pluginId, String logicalId) {
    final raw = '$pluginId:$logicalId';
    var hash = 0x811c9dc5;
    for (var i = 0; i < raw.length; i++) {
      hash ^= raw.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return 100000 + (hash % 800000);
  }

  /// Displays a plugin notification and optionally persists an action HTTP call.
  Future<bool> show({
    required PluginManifest manifest,
    required Map<String, dynamic> payload,
  }) async {
    if (!manifest.hasPermission(PluginPermission.notify)) {
      throw PluginNotifyException(
        'Plugin "${manifest.id}" did not declare the "notify" permission',
      );
    }

    final logicalId = (payload['id'] as String? ?? 'default').trim();
    final title = (payload['title'] as String? ?? manifest.name).trim();
    final body = (payload['body'] as String? ?? '').trim();
    final ongoing = (payload['ongoing'] as bool?) ?? false;
    final actionLabel = (payload['actionLabel'] as String?)?.trim();
    final rawActionHttp = payload['actionHttp'];

    if (rawActionHttp != null) {
      if (!manifest.hasPermission(PluginPermission.http)) {
        throw const PluginNotifyException(
          'actionHttp requires the "http" permission',
        );
      }
      if (rawActionHttp is! Map) {
        throw const PluginNotifyException('actionHttp must be an object');
      }
      final actionMap = Map<String, dynamic>.from(rawActionHttp);
      final rawUrl = (actionMap['url'] as String? ?? '').trim();
      final uri = Uri.tryParse(rawUrl);
      if (uri == null ||
          !PluginSecurity.isDomainAllowed(uri, manifest.allowedDomains)) {
        throw PluginNotifyException(
          'actionHttp domain is not allowed by manifest: $rawUrl',
        );
      }
    }

    final notifId = notificationIdFor(manifest.id, logicalId);
    final key = '$_storagePrefix$notifId';
    final prefs = await SharedPreferences.getInstance();

    if (rawActionHttp is Map) {
      final stored = {
        'manifest': manifest.toJson(),
        'request': Map<String, dynamic>.from(rawActionHttp),
      };
      await prefs.setString(key, jsonEncode(stored));
    } else {
      await prefs.remove(key);
    }

    if (kIsWeb) return false;

    final actions = <AndroidNotificationAction>[];
    if (actionLabel != null && actionLabel.isNotEmpty) {
      actions.add(
        AndroidNotificationAction(
          actionId,
          actionLabel,
          showsUserInterface: false,
          cancelNotification: true,
        ),
      );
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        ongoing: ongoing,
        autoCancel: !ongoing,
        actions: actions,
      ),
      iOS: const DarwinNotificationDetails(),
    );

    await _plugin.show(
      notifId,
      title,
      body,
      details,
      payload: '$payloadPrefix$notifId',
    );
    return true;
  }

  /// Dismisses a plugin notification and removes any stored action payload.
  Future<bool> dismiss({
    required PluginManifest manifest,
    required String logicalId,
  }) async {
    final notifId = notificationIdFor(manifest.id, logicalId.trim());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_storagePrefix$notifId');
    if (!kIsWeb) {
      await _plugin.cancel(notifId);
    }
    return true;
  }

  /// Handles notification action callbacks emitted by `flutter_local_notifications`.
  /// Returns true if [response] belonged to a plugin notification.
  static Future<bool> handleNotificationResponse(
    NotificationResponse response, {
    FlutterLocalNotificationsPlugin? plugin,
    Dio? dio,
  }) async {
    final payload = response.payload ?? '';
    if (!payload.startsWith(payloadPrefix)) return false;

    final idStr = payload.substring(payloadPrefix.length);
    final notifId = int.tryParse(idStr);
    if (notifId == null) return true;

    if (response.actionId != actionId) {
      return true;
    }

    final prefs = await SharedPreferences.getInstance();
    final key = '$_storagePrefix$notifId';
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return true;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final manifest = PluginManifest.fromJson(
          Map<String, dynamic>.from(decoded['manifest'] as Map),
        );
        final request = Map<String, dynamic>.from(decoded['request'] as Map);
        final proxy = PluginHttpProxy(dio: dio);
        await proxy.execute(manifest: manifest, request: request);
      }
    } catch (e) {
      debugPrint('Plugin notification action failed: $e');
    } finally {
      await prefs.remove(key);
      try {
        await (plugin ?? FlutterLocalNotificationsPlugin()).cancel(notifId);
      } catch (_) {}
    }
    return true;
  }
}
