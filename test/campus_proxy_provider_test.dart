import 'package:ChillEast/app/router/app_route_registry.dart';
import 'package:ChillEast/core/state/campus_proxy_provider.dart';
import 'package:ChillEast/core/storage/local_key_value_store.dart';
import 'package:ChillEast/features/profile/screens/campus_proxy_settings_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryKeyValueStore implements LocalKeyValueStore {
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

void main() {
  test('campusProxyModeProvider syncs with webVpnProxyControllerProvider',
      () async {
    final store = _InMemoryKeyValueStore();
    await store.setString(CampusProxyModeNotifier.storageKey, 'webvpn');

    final container = ProviderContainer(
      overrides: [
        localKeyValueStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(webVpnProxyControllerProvider);
    container.read(campusProxyModeProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(campusProxyModeProvider), CampusProxyMode.webvpn);
    expect(controller.mode, CampusProxyMode.webvpn);
    expect(controller.isWebVpnActive, isTrue);

    await container
        .read(campusProxyModeProvider.notifier)
        .setMode(CampusProxyMode.direct);
    expect(controller.mode, CampusProxyMode.direct);
    expect(controller.isWebVpnActive, isFalse);
    expect(
      await store.getString(CampusProxyModeNotifier.storageKey),
      'direct',
    );
  });

  testWidgets('CampusProxySettingsScreen displays and updates three modes',
      (tester) async {
    final store = _InMemoryKeyValueStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localKeyValueStoreProvider.overrideWithValue(store),
        ],
        child: const MaterialApp(
          home: CampusProxySettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('自动'), findsOneWidget);
    expect(find.text('直连'), findsOneWidget);
    expect(find.text('WebVPN'), findsOneWidget);

    await tester.tap(find.text('WebVPN'));
    await tester.pumpAndSettle();
    expect(
      await store.getString(CampusProxyModeNotifier.storageKey),
      'webvpn',
    );

    await tester.tap(find.text('直连'));
    await tester.pumpAndSettle();
    expect(
      await store.getString(CampusProxyModeNotifier.storageKey),
      'direct',
    );
  });

  test('campus_proxy_settings route is registered in AppRouteRegistry', () {
    expect(AppRouteRegistry.pages.containsKey('campus_proxy_settings'), isTrue);
    expect(
      AppRouteRegistry.createScreenWidget('campus_proxy_settings'),
      isA<CampusProxySettingsScreen>(),
    );
  });
}
