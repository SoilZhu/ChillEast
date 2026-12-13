import 'package:ChillEast/core/adapters/host_ports_adapters.dart';
import 'package:ChillEast/features/workspace/screens/hot_water_screen.dart';
import 'package:ChillEast/features/workspace/services/hot_water_service.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object?> _data = {};

  @override
  Future<String?> getString(String key) async => _data[key] as String?;

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<void> setString(String key, String value) async => _data[key] = value;
}

class _FakeHotWaterGateway implements HotWaterGateway {
  bool failBusy = false;
  String? startedPoscode;
  String? stoppedPoscode;

  @override
  Future<List<HotWaterRecord>> getRecords() async => const [
        HotWaterRecord(
          poscode: '123456',
          beginTime: '2026-12-13 21:05:12',
          duration: '00:08:32',
          amount: '1.20',
        ),
      ];

  @override
  Future<HotWaterValveResult> start(String poscode) async {
    if (failBusy) {
      throw HotWaterValveException(
        type: HotWaterValveError.busy,
        message: '设备正在被他人使用',
        cmdrecno: '9',
      );
    }
    startedPoscode = poscode;
    return HotWaterValveResult(poscode: poscode, posname: '10栋412');
  }

  @override
  Future<void> stop(String poscode) async {
    stoppedPoscode = poscode;
  }
}

void main() {
  testWidgets('HotWaterScreen starts, stops, and renders records',
      (tester) async {
    final kv = _InMemoryKeyValueStore();
    final gateway = _FakeHotWaterGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(kv),
          hotWaterServiceProvider.overrideWith(
            (ref) => HotWaterService(ref, gateway: gateway),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('zh'),
          home: HotWaterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2026-12-13 21:05:12'), findsOneWidget);
    expect(find.text('-¥1.20'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('开始用水'));
    await tester.pumpAndSettle();

    expect(gateway.startedPoscode, '123456');
    expect(find.text('10栋412'), findsOneWidget);
    expect(find.text('结束用水'), findsOneWidget);
    expect(await kv.getString('hot_water_last_poscode'), '123456');

    await tester.tap(find.text('结束用水'));
    await tester.pumpAndSettle();

    expect(gateway.stoppedPoscode, '123456');
    expect(find.text('开始用水'), findsOneWidget);
  });

  testWidgets('HotWaterScreen maps busy valve error cleanly', (tester) async {
    final kv = _InMemoryKeyValueStore();
    final gateway = _FakeHotWaterGateway()..failBusy = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(kv),
          hotWaterServiceProvider.overrideWith(
            (ref) => HotWaterService(ref, gateway: gateway),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('zh'),
          home: HotWaterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '654321');
    await tester.tap(find.text('开始用水'));
    await tester.pumpAndSettle();

    expect(find.text('设备正在被他人使用，请稍后再试'), findsOneWidget);
  });
}
