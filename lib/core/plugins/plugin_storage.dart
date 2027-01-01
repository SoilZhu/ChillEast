import 'package:shared_preferences/shared_preferences.dart';

/// Isolated per-plugin key-value storage backed by [SharedPreferences].
///
/// Keys are strictly namespaced as `plugin_kv:<pluginId>:<key>` so plugins
/// cannot read or overwrite host data or other plugins' data.
class PluginStorage {
  static const String _rootPrefix = 'plugin_kv:';

  final SharedPreferences? _prefs;

  PluginStorage({SharedPreferences? prefs}) : _prefs = prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ?? await SharedPreferences.getInstance();

  String _fullKey(String pluginId, String key) => '$_rootPrefix$pluginId:$key';

  String _pluginPrefix(String pluginId) => '$_rootPrefix$pluginId:';

  Future<String?> get(String pluginId, String key) async {
    final prefs = await _instance();
    return prefs.getString(_fullKey(pluginId, key));
  }

  Future<void> set(String pluginId, String key, String value) async {
    final prefs = await _instance();
    await prefs.setString(_fullKey(pluginId, key), value);
  }

  Future<void> remove(String pluginId, String key) async {
    final prefs = await _instance();
    await prefs.remove(_fullKey(pluginId, key));
  }

  /// Removes every key stored by [pluginId] (called on uninstall).
  Future<void> clearPlugin(String pluginId) async {
    final prefs = await _instance();
    final prefix = _pluginPrefix(pluginId);
    final keysToRemove =
        prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
    for (final key in keysToRemove) {
      await prefs.remove(key);
    }
  }
}
