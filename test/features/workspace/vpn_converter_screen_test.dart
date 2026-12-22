import 'package:ChillEast/features/workspace/screens/vpn_converter_screen.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final codec = WebVpnUrlCodec();

  Future<void> mountScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('zh'),
        home: VpnConverterScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  String readConvertedUrl(WidgetTester tester) {
    final selectable =
        tester.widget<SelectableText>(find.byType(SelectableText));
    return selectable.data ?? '';
  }

  group('VpnConverterScreen URL conversion', () {
    testWidgets('converts http URL with path', (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'http://jwxt.hunau.edu.cn/login',
      );
      await tester.pump();

      final expected =
          'https://${codec.vpnHost}/http/${codec.encryptHost('jwxt.hunau.edu.cn')}/login';
      expect(readConvertedUrl(tester), expected);
      expect(
        readConvertedUrl(tester),
        codec.encode(Uri.parse('http://jwxt.hunau.edu.cn/login')).toString(),
      );
    });

    testWidgets('converts https URL with path and query', (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'https://jwxt.hunau.edu.cn/jsxsd/xsmain?tab=1',
      );
      await tester.pump();

      final expected =
          'https://${codec.vpnHost}/https/${codec.encryptHost('jwxt.hunau.edu.cn')}/jsxsd/xsmain?tab=1';
      expect(readConvertedUrl(tester), expected);
      expect(
        readConvertedUrl(tester),
        codec
            .encode(Uri.parse('https://jwxt.hunau.edu.cn/jsxsd/xsmain?tab=1'))
            .toString(),
      );
    });

    testWidgets('defaults schemeless input to http', (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'jwxt.hunau.edu.cn/index.html',
      );
      await tester.pump();

      final expected =
          'https://${codec.vpnHost}/http/${codec.encryptHost('jwxt.hunau.edu.cn')}/index.html';
      expect(readConvertedUrl(tester), expected);
    });

    for (final proto in ['ssh', 'vnc', 'telnet', 'rdp']) {
      testWidgets('converts $proto URL and preserves protocol', (tester) async {
        await mountScreen(tester);

        await tester.enterText(
          find.byType(TextField),
          '$proto://lab.hunau.edu.cn',
        );
        await tester.pump();

        final expected =
            'https://${codec.vpnHost}/$proto/${codec.encryptHost('lab.hunau.edu.cn')}';
        expect(readConvertedUrl(tester), expected);
      });
    }

    testWidgets('converts bracketed IPv6 URL with and without port',
        (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'http://[2001:da8:d000::1]/status',
      );
      await tester.pump();

      final expectedWithoutPort =
          'https://${codec.vpnHost}/http/${codec.encryptHost('[2001:da8:d000::1]')}/status';
      expect(readConvertedUrl(tester), expectedWithoutPort);

      await tester.enterText(
        find.byType(TextField),
        'https://[2001:da8:d000::1]:8443/api/v1',
      );
      await tester.pump();

      final expectedWithPort =
          'https://${codec.vpnHost}/https-8443/${codec.encryptHost('[2001:da8:d000::1]')}/api/v1';
      expect(readConvertedUrl(tester), expectedWithPort);
    });

    testWidgets('preserves explicit ports including default and custom ports',
        (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'https://example.com:8443/app/home',
      );
      await tester.pump();

      expect(
        readConvertedUrl(tester),
        'https://${codec.vpnHost}/https-8443/${codec.encryptHost('example.com')}/app/home',
      );

      await tester.enterText(
        find.byType(TextField),
        'http://jwxt.hunau.edu.cn:80/login',
      );
      await tester.pump();

      expect(
        readConvertedUrl(tester),
        'https://${codec.vpnHost}/http-80/${codec.encryptHost('jwxt.hunau.edu.cn')}/login',
      );

      await tester.enterText(
        find.byType(TextField),
        'ssh://10.0.0.12:2222',
      );
      await tester.pump();

      expect(
        readConvertedUrl(tester),
        'https://${codec.vpnHost}/ssh-2222/${codec.encryptHost('10.0.0.12')}',
      );
    });

    testWidgets('clears converted result when input becomes empty',
        (tester) async {
      await mountScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'https://jwxt.hunau.edu.cn',
      );
      await tester.pump();
      expect(find.byType(SelectableText), findsOneWidget);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(find.byType(SelectableText), findsNothing);
    });
  });
}
