import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ChillEast/core/storage/local_key_value_store.dart';

void main() {
  group('SharedPreferencesKeyValueStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'legacy_string': 'v1.1.1',
        'legacy_int': 42,
        'legacy_double': 1.5,
        'legacy_bool': true,
        'legacy_list': ['a', 'b'],
      });
    });

    test('reads and writes exact SharedPreferences keys for upgrade compatibility',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final store = container.read(localKeyValueStoreProvider);
      expect(await store.getString('legacy_string'), 'v1.1.1');
      expect(await store.getInt('legacy_int'), 42);
      expect(await store.getDouble('legacy_double'), 1.5);
      expect(await store.getBool('legacy_bool'), isTrue);
      expect(await store.getStringList('legacy_list'), ['a', 'b']);

      await store.setString('new_key', 'hello');
      expect(await store.containsKey('new_key'), isTrue);
      expect(await store.getString('new_key'), 'hello');

      await store.remove('new_key');
      expect(await store.containsKey('new_key'), isFalse);
    });
  });
}
