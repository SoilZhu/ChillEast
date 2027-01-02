import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/widgets/simple_webview_screen.dart';
import 'package:ChillEast/features/campus_bus/providers/campus_bus_provider.dart';
import 'package:ChillEast/features/campus_bus/screens/campus_bus_map_screen.dart';
import 'package:ChillEast/core/utils/coordinate_converter.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ChillEast/l10n/app_localizations.dart';

void main() {
  group('CampusBusTracker & CoordinateConverter Tests', () {
    test('CampusBusTracker routes and stops definitions are complete and valid', () {
      final tracker = CampusBusTracker();
      expect(tracker.routes.length, equals(2));
      for (final route in tracker.routes) {
        expect(route.label.isNotEmpty, isTrue);
        expect(route.stops, isNotEmpty);
        for (final stop in route.stops) {
          expect(stop.name.isNotEmpty, isTrue);
          expect(stop.point.lat, inInclusiveRange(28.0, 29.0));
          expect(stop.point.lng, inInclusiveRange(112.0, 114.0));
        }
      }
      final nearest = tracker.nearestStop(CampusBusTracker.defaultOrigin);
      expect(nearest.name.isNotEmpty, isTrue);
    });

    test('CampusBusMapLayer tileUrl generates valid URLs for all layers', () {
      final tencentLight = CampusBusMapLayer.tencent.tileUrl(10, 20, 15);
      final tencentDark = CampusBusMapLayer.tencent.tileUrl(10, 20, 15, dark: true);
      final amap = CampusBusMapLayer.amap.tileUrl(10, 20, 15);
      final amapSat = CampusBusMapLayer.amapSatellite.tileUrl(10, 20, 15);

      expect(tencentLight, contains('styleid=1'));
      expect(tencentDark, contains('styleid=4'));
      expect(amap, contains('autonavi.com'));
      expect(amapSat, contains('style=6'));
    });

    test('CoordinateConverter converts WGS84 to GCJ02', () {
      final gcj = CoordinateConverter.wgs84ToGcj02(28.18, 112.93);
      expect(gcj.length, equals(2));
      expect(gcj[0], isNot(equals(28.18)));
      expect(gcj[1], isNot(equals(112.93)));

      final outside = CoordinateConverter.wgs84ToGcj02(37.7749, -122.4194);
      expect(outside, equals([37.7749, -122.4194]));
    });
  });

  group('CampusBusMapScreen Tests', () {
    Widget buildTestScreen() {
      return const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        home: CampusBusMapScreen(),
      );
    }

    testWidgets('Renders CampusBusMapScreen with AppBar and SimpleWebViewScreen',
        (WidgetTester tester) async {
      SimpleWebViewScreen.debugWebViewBuilder = (_, url) => Text(url);
      addTearDown(() {
        SimpleWebViewScreen.debugWebViewBuilder = null;
      });

      await tester.pumpWidget(buildTestScreen());
      await tester.pumpAndSettle();

      // Verify AppBar exists with title
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.text('校内公交线路'), findsOneWidget);

      // Verify SimpleWebViewScreen is rendered with the expected map URL
      expect(find.byType(SimpleWebViewScreen), findsOneWidget);
      expect(
        find.text('https://eastchill-apk.soilzhu.su/pic/campus-bus-map.png'),
        findsOneWidget,
      );
    });
  });
}
