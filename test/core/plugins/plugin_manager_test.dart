import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:ChillEast/core/plugins/plugin_ble_bridge.dart';
import 'package:ChillEast/core/plugins/plugin_http_proxy.dart';
import 'package:ChillEast/core/plugins/plugin_manifest.dart';
import 'package:ChillEast/core/plugins/plugin_manager.dart';
import 'package:ChillEast/core/plugins/plugin_registry_client.dart';
import 'package:ChillEast/core/plugins/plugin_storage.dart';
import 'package:ChillEast/core/plugins/scan_router.dart';
import 'package:ChillEast/core/services/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _buildArchive(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, content) {
    final data = utf8.encode(content);
    archive.addFile(ArchiveFile(name, data.length, data));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  late Directory tempDir;
  late SharedPreferences prefs;
  late PluginManager manager;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    tempDir = await Directory.systemTemp.createTemp('chilleast_plugins_test_');
    manager = PluginManager(
      resolveBaseDir: () async => tempDir,
      storage: PluginStorage(prefs: prefs),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('installs, routes scan, isolates storage, toggles, and uninstalls',
      () async {
    final zipBytes = _buildArchive({
      'manifest.json': jsonEncode({
        'manifestVersion': 1,
        'id': 'org.example.hello',
        'name': 'Hello Demo',
        'version': '1.0.0',
        'entry': 'index.html',
        'permissions': ['storage'],
        'scanRules': [
          {
            'id': 'hello-qr',
            'label': 'Open Hello',
            'priority': 100,
            'prefix': 'demo://',
            'pattern': r'^demo://([A-Za-z0-9]+)$',
          },
        ],
      }),
      'index.html': '<!doctype html><html><body>Hello</body></html>',
    });

    final installed = await manager.installFromArchiveBytes(zipBytes);
    expect(installed.manifest.id, 'org.example.hello');
    expect(await File('${installed.installDir}/index.html').exists(), isTrue);

    // ScanRouter matches enabled plugin
    final matches = manager.buildScanRouter().resolve('demo://room42');
    expect(matches.length, 1);
    expect(matches.first.pluginId, 'org.example.hello');
    expect(matches.first.payload.groups, ['room42']);

    // Storage is isolated per plugin and cleared on uninstall
    await prefs.setString('host_key', 'keep_me');
    await manager.storage.set('org.example.hello', 'token', 'abc');
    expect(await manager.storage.get('org.example.other', 'token'), isNull);
    expect(await manager.storage.get('org.example.hello', 'token'), 'abc');

    // Disabling immediately removes plugin from ScanRouter
    await manager.setEnabled('org.example.hello', false);
    expect(manager.buildScanRouter().resolve('demo://room42'), isEmpty);

    // Uninstalling deletes directory and clears plugin storage only
    await manager.uninstall('org.example.hello');
    expect(manager.state.plugins, isEmpty);
    expect(await Directory(installed.installDir).exists(), isFalse);
    expect(await manager.storage.get('org.example.hello', 'token'), isNull);
    expect(prefs.getString('host_key'), 'keep_me');
  });

  test('rejects archive containing zip-slip path traversal', () async {
    final zipBytes = _buildArchive({
      'manifest.json': jsonEncode({
        'manifestVersion': 1,
        'id': 'org.example.evil',
        'name': 'Evil',
        'version': '1.0.0',
        'entry': 'index.html',
      }),
      '../escape.txt': 'nope',
      'index.html': '<html></html>',
    });

    expect(
      () => manager.installFromArchiveBytes(zipBytes),
      throwsA(isA<PluginValidationException>()),
    );
  });

  test('http proxy rejects domains outside allowedDomains', () async {
    final manifest = PluginManifest.fromJson({
      'manifestVersion': 1,
      'id': 'org.example.net',
      'name': 'Net',
      'version': '1.0.0',
      'entry': 'index.html',
      'permissions': ['http'],
      'allowedDomains': ['api.example.com'],
    });

    final proxy = PluginHttpProxy();
    expect(
      () => proxy.execute(
        manifest: manifest,
        request: {'url': 'https://evil-example.com/steal'},
      ),
      throwsA(isA<PluginHttpDeniedException>()),
    );
  });

  test('built-in HotWaterScanHandler matches poscode URL and 6-digit code', () {
    final router = ScanRouter(builtinHandlers: const [HotWaterScanHandler()]);

    final urlMatches = router.resolve('https://example.edu/water?poscode=123456');
    expect(urlMatches.length, 1);
    expect(urlMatches.first.targetId, HotWaterScanHandler.targetId);
    expect(urlMatches.first.payload.groups, ['123456']);

    final codeMatches = router.resolve('654321');
    expect(codeMatches.length, 1);
    expect(codeMatches.first.payload.groups, ['654321']);

    expect(router.resolve('https://example.edu/other'), isEmpty);
  });

  test('HomeWidgetService accepts scan and self-describing plugin entries', () {
    final fullId =
        PluginEntry.fullActionId('app.cleanwash.chilleast', 'wash-home');
    expect(PluginEntry.parseActionId(fullId), (
      pluginId: 'app.cleanwash.chilleast',
      entryId: 'wash-home',
    ));
    expect(HomeWidgetService.isSupportedWidgetAction('scan'), isTrue);
    expect(HomeWidgetService.isSupportedWidgetAction(fullId), isTrue);

    final quick = HomeWidgetService.buildQuickMap(
      ids: ['scan', fullId],
      labelOf: (id) => id == 'scan' ? '扫一扫' : id,
      dynamicMeta: {
        fullId: {
          'label': '净洗洗衣',
          'emoji': '🧺',
          'icon': 'local_laundry_service',
          'color': 0xFF09C489,
        },
      },
    );
    final items = quick['items'] as List;
    expect(items.length, 2);
    expect(items[0]['id'], 'scan');
    expect(items[1]['label'], '净洗洗衣');
    expect(items[1]['icon'], 'local_laundry_service');
  });

  test('PluginBleBridge encodes/decodes hex and enforces service whitelist', () {
    expect(PluginBleBridge.bytesToHex([0x0A, 0xFF, 0x00]), '0aff00');
    expect(PluginBleBridge.hexToBytes('0A FF:00'), [0x0A, 0xFF, 0x00]);
    expect(
      () => PluginBleBridge.hexToBytes('abc'),
      throwsA(isA<PluginBleException>()),
    );
    expect(
      PluginBleBridge.isServiceAllowed(
        '0000FFE0-0000-1000-8000-00805F9B34FB',
        ['0000ffe0-0000-1000-8000-00805f9b34fb'],
      ),
      isTrue,
    );
    expect(
      PluginBleBridge.isServiceAllowed(
        '00001800-0000-1000-8000-00805f9b34fb',
        ['0000ffe0-0000-1000-8000-00805f9b34fb'],
      ),
      isFalse,
    );
  });

  test('comparePluginVersions orders semver tags properly', () {
    expect(comparePluginVersions('v1.2.0', '1.1.9'), greaterThan(0));
    expect(comparePluginVersions('1.0.0', 'v1.0.0'), 0);
    expect(comparePluginVersions('1.0.1', '1.1.0'), lessThan(0));
    expect(comparePluginVersions('2.0.0-beta.1', '1.9.9'), greaterThan(0));
  });
}
