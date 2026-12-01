import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unified key-value persistence abstraction for local app settings and caches.
///
/// Preserves exact `SharedPreferences` keys and value types so upgrades from
/// earlier app versions (e.g. 1.1.1) remain 100% compatible, while allowing
/// callers and tests to depend on an injectable interface.
abstract class LocalKeyValueStore {
  Future<String?> getString(String key);
  Future<bool> setString(String key, String value);

  Future<int?> getInt(String key);
  Future<bool> setInt(String key, int value);

  Future<double?> getDouble(String key);
  Future<bool> setDouble(String key, double value);

  Future<bool?> getBool(String key);
  Future<bool> setBool(String key, bool value);

  Future<List<String>?> getStringList(String key);
  Future<bool> setStringList(String key, List<String> value);

  Future<bool> remove(String key);
  Future<bool> containsKey(String key);
}

/// Default [LocalKeyValueStore] backed by [SharedPreferences.getInstance].
class SharedPreferencesKeyValueStore implements LocalKeyValueStore {
  const SharedPreferencesKeyValueStore([this._prefs]);

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _resolve() async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<String?> getString(String key) async =>
      (await _resolve()).getString(key);

  @override
  Future<bool> setString(String key, String value) async =>
      (await _resolve()).setString(key, value);

  @override
  Future<int?> getInt(String key) async => (await _resolve()).getInt(key);

  @override
  Future<bool> setInt(String key, int value) async =>
      (await _resolve()).setInt(key, value);

  @override
  Future<double?> getDouble(String key) async =>
      (await _resolve()).getDouble(key);

  @override
  Future<bool> setDouble(String key, double value) async =>
      (await _resolve()).setDouble(key, value);

  @override
  Future<bool?> getBool(String key) async => (await _resolve()).getBool(key);

  @override
  Future<bool> setBool(String key, bool value) async =>
      (await _resolve()).setBool(key, value);

  @override
  Future<List<String>?> getStringList(String key) async =>
      (await _resolve()).getStringList(key);

  @override
  Future<bool> setStringList(String key, List<String> value) async =>
      (await _resolve()).setStringList(key, value);

  @override
  Future<bool> remove(String key) async => (await _resolve()).remove(key);

  @override
  Future<bool> containsKey(String key) async =>
      (await _resolve()).containsKey(key);
}

/// Riverpod provider for the shared [LocalKeyValueStore].
final localKeyValueStoreProvider = Provider<LocalKeyValueStore>((ref) {
  return const SharedPreferencesKeyValueStore();
});
