import 'package:ChillEast/features/campus_bus/providers/campus_bus_provider.dart';
import 'package:ChillEast/features/campus_bus/screens/bus_tracking_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCampusBusGateway implements CampusBusGateway {
  @override
  Future<CampusBusSnapshot> fetchLiveGps() async {
    return CampusBusSnapshot.fromJson({
      'data': {
        'server_time': 1000,
        'service_time': {'start': '07:00', 'end': '21:30'},
        'gps_data': [
          {
            'bus_id': 10,
            'lat': 28.18453,
            'lng': 113.08455,
            'direct': 90,
            'speed': 16,
            'status': 1,
            'age': 0,
            'updated_at': 1000,
          },
          {
            'bus_id': 8,
            'lat': 28.181948,
            'lng': 113.084995,
            'direct': 0,
            'speed': 16,
            'status': 1,
            'age': 0,
            'updated_at': 1000,
          },
        ],
      },
    });
  }
}

void main() {
  Widget buildApp(Size size) {
    return ProviderScope(
      overrides: [
        campusBusGatewayProvider.overrideWithValue(_FakeCampusBusGateway()),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: const BusTrackingScreen(),
        ),
      ),
    );
  }

  testWidgets('Desktop view defaults to 双环同显 and switches modes', (tester) async {
    tester.view.physicalSize = const Size(1270, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildApp(const Size(1270, 800)));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.text('图书馆'), findsAtLeastNWidgets(2));
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('内环(顺时针)'), findsNWidgets(2));
    expect(find.text('外环(逆时针)'), findsNWidgets(2));
    expect(find.text('10'), findsAtLeastNWidgets(1));
    expect(find.text('8'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('内环(顺时针)').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('10 号车'), findsOneWidget);

    await tester.tap(find.text('外环(逆时针)').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('8 号车'), findsOneWidget);

    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('二教南').last);
    await tester.pumpAndSettle();
    final diagramScroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).last,
    );
    expect(diagramScroll.controller!.offset, greaterThan(100));
  });

  testWidgets('Mobile view renders bottom sheet with 双环同显', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildApp(const Size(390, 844)));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('内环(顺时针)'), findsNWidgets(2));
    expect(find.text('外环(逆时针)'), findsNWidgets(2));
  });

  testWidgets('Excludes initially parked vehicle on entry', (tester) async {
    tester.view.physicalSize = const Size(1270, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          campusBusGatewayProvider.overrideWithValue(
            _ParkedAndMovingCampusBusGateway(),
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(1270, 800)),
            child: BusTrackingScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('10'), findsAtLeastNWidgets(1));
    expect(find.text('99'), findsNothing);
  });
}

class _ParkedAndMovingCampusBusGateway implements CampusBusGateway {
  @override
  Future<CampusBusSnapshot> fetchLiveGps() async {
    return CampusBusSnapshot.fromJson({
      'data': {
        'server_time': 1000,
        'service_time': {'start': '07:00', 'end': '21:30'},
        'gps_data': [
          {
            'bus_id': 10,
            'lat': 28.18453,
            'lng': 113.08455,
            'direct': 90,
            'speed': 16,
            'status': 1,
            'age': 0,
            'updated_at': 1000,
          },
          {
            'bus_id': 99,
            'lat': 28.181948,
            'lng': 113.084995,
            'direct': 0,
            'speed': 0,
            'status': 2,
            'age': 0,
            'updated_at': 1000,
          },
        ],
      },
    });
  }
}
