import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:ChillEast/core/plugins/plugin_http_proxy.dart';
import 'package:ChillEast/core/plugins/plugin_manifest.dart';
import 'package:ChillEast/core/plugins/plugin_manager.dart';
import 'package:ChillEast/core/plugins/plugin_storage.dart';
import 'package:ChillEast/core/plugins/scan_router.dart';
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
}
