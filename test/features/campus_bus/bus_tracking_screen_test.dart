import 'package:ChillEast/core/utils/coordinate_converter.dart';
import 'package:ChillEast/features/campus_bus/providers/campus_bus_provider.dart';
import 'package:ChillEast/features/campus_bus/screens/bus_tracking_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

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

  test('Converts WGS-84 device origin to GCJ-02', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const wgsLat = 28.18453;
    const wgsLng = 113.08455;
    final expectedGcj = CoordinateConverter.wgs84ToGcj02(wgsLat, wgsLng);

    final container = ProviderContainer(
      overrides: [
        campusBusGatewayProvider.overrideWithValue(_FakeCampusBusGateway()),
        campusBusGeolocatorProvider.overrideWithValue(
          _FakeGeolocatorPlatform(
            Position(
              latitude: wgsLat,
              longitude: wgsLng,
              timestamp: DateTime(2026),
              accuracy: 10,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 0,
              speedAccuracy: 0,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(campusBusControllerProvider, (_, __) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(campusBusControllerProvider);
    expect(state.originPoint.lat, closeTo(expectedGcj[0], 1e-6));
    expect(state.originPoint.lng, closeTo(expectedGcj[1], 1e-6));
    expect(state.originPoint.lat, isNot(closeTo(wgsLat, 1e-5)));
  });

  test('Retains previously moving vehicle when it later parks', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final gateway = _SequentialCampusBusGateway();
    final container = ProviderContainer(
      overrides: [
        campusBusGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(campusBusControllerProvider, (_, __) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    var vehicles = container.read(campusBusControllerProvider).vehicles;
    expect(vehicles.map((v) => v.id), equals([10]));

    gateway.parkPreviouslyMovingBus = true;
    await container.read(campusBusControllerProvider.notifier).refresh();

    vehicles = container.read(campusBusControllerProvider).vehicles;
    expect(vehicles.map((v) => v.id), equals([10]));
    expect(vehicles.single.moving, isFalse);
  });
}

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  _FakeGeolocatorPlatform(this._position);

  final Position _position;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async =>
      _position;
}

class _SequentialCampusBusGateway implements CampusBusGateway {
  bool parkPreviouslyMovingBus = false;

  @override
  Future<CampusBusSnapshot> fetchLiveGps() async {
    return CampusBusSnapshot.fromJson({
      'data': {
        'server_time': parkPreviouslyMovingBus ? 1005 : 1000,
        'service_time': {'start': '07:00', 'end': '21:30'},
        'gps_data': [
          {
            'bus_id': 10,
            'lat': 28.18453,
            'lng': 113.08455,
            'direct': 90,
            'speed': parkPreviouslyMovingBus ? 0 : 16,
            'status': parkPreviouslyMovingBus ? 2 : 1,
            'age': 0,
            'updated_at': parkPreviouslyMovingBus ? 1005 : 1000,
          },
          {
            'bus_id': 99,
            'lat': 28.181948,
            'lng': 113.084995,
            'direct': 0,
            'speed': 0,
            'status': 2,
            'age': 0,
            'updated_at': parkPreviouslyMovingBus ? 1005 : 1000,
          },
        ],
      },
    });
  }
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
