import 'package:ChillEast/core/plugins/plugin_manifest.dart';
import 'package:ChillEast/core/plugins/plugin_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PluginSecurity', () {
    test('enforces dot-bounded domain whitelist', () {
      const allowed = ['example.com'];

      expect(
        PluginSecurity.isDomainAllowed(
          Uri.parse('https://example.com/a'),
          allowed,
        ),
        isTrue,
      );
      expect(
        PluginSecurity.isDomainAllowed(
          Uri.parse('https://api.example.com/v1'),
          allowed,
        ),
        isTrue,
      );
      expect(
        PluginSecurity.isDomainAllowed(
          Uri.parse('https://evil-example.com/v1'),
          allowed,
        ),
        isFalse,
      );
      expect(
        PluginSecurity.isDomainAllowed(
          Uri.parse('file:///tmp/index.html'),
          allowed,
        ),
        isFalse,
      );
    });

    test('enforces scheme whitelist', () {
      const schemes = ['https', 'alipays'];
      expect(
        PluginSecurity.isSchemeAllowed(
          Uri.parse('alipays://platformapi/startapp'),
          schemes,
        ),
        isTrue,
      );
      expect(
        PluginSecurity.isSchemeAllowed(
          Uri.parse('javascript:alert(1)'),
          schemes,
        ),
        isFalse,
      );
    });

    test('resolves safe file path strictly within root', () {
      final path = PluginSecurity.resolveSafeFilePath(
        '/tmp/plugin_root',
        'assets/index.html',
      );
      expect(path, '/tmp/plugin_root/assets/index.html');
      expect(
        () => PluginSecurity.resolveSafeFilePath(
          '/tmp/plugin_root',
          '../outside.html',
        ),
        throwsA(isA<PluginValidationException>()),
      );
    });
  });
}
