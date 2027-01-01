import 'package:ChillEast/core/plugins/plugin_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PluginManifest', () {
    test('parses valid manifest v1', () {
      final manifest = PluginManifest.fromJson({
        'manifestVersion': 1,
        'id': 'org.example.hello',
        'name': 'Hello Plugin',
        'version': '1.0.0',
        'description': 'A demo plugin',
        'entry': 'main.js',
        'ui': 'xml',
        'permissions': ['storage', 'http', 'external_launch'],
        'allowedDomains': ['API.Example.com', 'example.org'],
        'allowedSchemes': ['HTTPS', 'alipays'],
        'scanRules': [
          {
            'id': 'hello-qr',
            'label': 'Hello QR',
            'priority': 10,
            'prefix': 'demo://',
            'pattern': r'^demo://([a-z0-9]+)$',
          },
        ],
        'entries': [
          {
            'id': 'main-entry',
            'title': 'Hello Entry',
            'location': 'functions',
            'icon': 'local_laundry_service',
          },
        ],
      });

      expect(manifest.id, 'org.example.hello');
      expect(manifest.ui, 'xml');
      expect(manifest.entries.length, 1);
      expect(manifest.entries.first.title, 'Hello Entry');
      expect(manifest.entries.first.location, 'functions');
      expect(manifest.entries.first.icon, 'local_laundry_service');
      expect(manifest.hasPermission(PluginPermission.storage), isTrue);
      expect(manifest.hasPermission(PluginPermission.http), isTrue);
      expect(manifest.hasPermission(PluginPermission.externalLaunch), isTrue);
      expect(manifest.hasPermission(PluginPermission.ble), isFalse);
      expect(manifest.allowedDomains, ['api.example.com', 'example.org']);
      expect(manifest.allowedSchemes, ['https', 'alipays']);
      expect(manifest.scanRules.length, 1);
      expect(manifest.scanRules.first.matchGroups('demo://abc123'), ['abc123']);
      expect(manifest.scanRules.first.matchGroups('other://abc123'), isNull);
    });

    test('rejects invalid id and unsupported version', () {
      expect(
        () => PluginManifest.fromJson({
          'manifestVersion': 2,
          'id': 'org.example.hello',
          'name': 'Bad',
          'version': '1.0.0',
          'entry': 'index.html',
        }),
        throwsA(isA<PluginValidationException>()),
      );

      expect(
        () => PluginManifest.fromJson({
          'manifestVersion': 1,
          'id': '../escape',
          'name': 'Bad',
          'version': '1.0.0',
          'entry': 'index.html',
        }),
        throwsA(isA<PluginValidationException>()),
      );
    });

    test('rejects unsafe entry path traversal', () {
      expect(
        () => PluginManifest.fromJson({
          'manifestVersion': 1,
          'id': 'org.example.hello',
          'name': 'Bad Path',
          'version': '1.0.0',
          'entry': '../secret.html',
        }),
        throwsA(isA<PluginValidationException>()),
      );

      expect(
        () => normalizeSafeRelativePath('/etc/passwd'),
        throwsA(isA<PluginValidationException>()),
      );

      expect(
        () => normalizeSafeRelativePath(r'sub\file.js'),
        throwsA(isA<PluginValidationException>()),
      );
    });

    test('rejects duplicate scan rule ids and invalid regex', () {
      expect(
        () => PluginManifest.fromJson({
          'manifestVersion': 1,
          'id': 'org.example.hello',
          'name': 'Dup Rules',
          'version': '1.0.0',
          'entry': 'index.html',
          'scanRules': [
            {'id': 'dup', 'label': 'One', 'prefix': 'a:'},
            {'id': 'dup', 'label': 'Two', 'prefix': 'b:'},
          ],
        }),
        throwsA(isA<PluginValidationException>()),
      );

      expect(
        () => PluginScanRule.fromJson({
          'id': 'bad-regex',
          'label': 'Bad',
          'pattern': '[unclosed',
        }),
        throwsA(isA<PluginValidationException>()),
      );
    });
  });
}
