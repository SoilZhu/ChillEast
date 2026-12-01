import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/adapters/host_ports_adapters.dart';
import 'package:ChillEast/core/storage/local_key_value_store.dart';
import 'package:ChillEast/core/utils/secure_storage_helper.dart';

class _FakeLocalKeyValueStore implements LocalKeyValueStore {
  final Map<String, Object?> _data = {};

  @override
  Future<bool> containsKey(String key) async => _data.containsKey(key);

  @override
  Future<bool?> getBool(String key) async => _data[key] as bool?;

  @override
  Future<double?> getDouble(String key) async => _data[key] as double?;

  @override
  Future<int?> getInt(String key) async => _data[key] as int?;

  @override
  Future<String?> getString(String key) async => _data[key] as String?;

  @override
  Future<List<String>?> getStringList(String key) async =>
      _data[key] as List<String>?;

  @override
  Future<bool> remove(String key) async => _data.remove(key) != null;

  @override
  Future<bool> setBool(String key, bool value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> setDouble(String key, double value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> setInt(String key, int value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> setStringList(String key, List<String> value) async {
    _data[key] = value;
    return true;
  }
}

class _FakeSecureStorageHelper extends SecureStorageHelper {
  String? _username;
  String? _password;

  @override
  Future<String?> getUsername() async => _username;

  @override
  Future<String?> getPassword() async => _password;

  @override
  Future<void> saveUsername(String username) async {
    _username = username;
  }

  @override
  Future<void> savePassword(String password) async {
    _password = password;
  }

  @override
  Future<void> clearCredentials() async {
    _username = null;
    _password = null;
  }
}

void main() {
  group('HostPorts Flutter adapters', () {
    test('LocalKeyValueStoreAdapter delegates get/set/remove', () async {
      final local = _FakeLocalKeyValueStore();
      final adapter = LocalKeyValueStoreAdapter(local);

      expect(await adapter.getString('k1'), isNull);
      await adapter.setString('k1', 'v1');
      expect(await adapter.getString('k1'), 'v1');
      await adapter.remove('k1');
      expect(await adapter.getString('k1'), isNull);
    });

    test('SecureStorageCredentialStore reads, saves, and clears credentials',
        () async {
      final helper = _FakeSecureStorageHelper();
      final store = SecureStorageCredentialStore(helper);

      expect(await store.readCredentials(), isNull);

      await store.saveCredentials(
        const CampusCredentials(username: '2024001', password: 'secret'),
      );
      final creds = await store.readCredentials();
      expect(creds, isNotNull);
      expect(creds!.username, '2024001');
      expect(creds.password, 'secret');

      await store.clearCredentials();
      expect(await store.readCredentials(), isNull);
    });

    test('ProviderContainer wires core HostPorts and CampusSessionManager', () {
      final container = ProviderContainer(
        overrides: [
          localKeyValueStoreProvider.overrideWithValue(_FakeLocalKeyValueStore()),
          secureStorageHelperProvider.overrideWithValue(_FakeSecureStorageHelper()),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(keyValueStoreProvider), isA<KeyValueStore>());
      expect(container.read(credentialStoreProvider), isA<CredentialStore>());
      expect(container.read(authGatewayProvider), isA<AuthGateway>());
      expect(
        container.read(campusSessionManagerProvider),
        isA<CampusSessionManager>(),
      );
    });
  });
}
