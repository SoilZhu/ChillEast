import 'package:ChillEast/core/utils/location_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

Position _makePosition({
  required double latitude,
  required double longitude,
  DateTime? timestamp,
}) {
  return Position(
    longitude: longitude,
    latitude: latitude,
    timestamp: timestamp ?? DateTime.now(),
    accuracy: 5.0,
    altitude: 0.0,
    altitudeAccuracy: 0.0,
    heading: 0.0,
    headingAccuracy: 0.0,
    speed: 0.0,
    speedAccuracy: 0.0,
  );
}

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  _FakeGeolocatorPlatform({
    this.lastKnownPosition,
    required this.onGetCurrentPosition,
  });

  final Position? lastKnownPosition;
  final Future<Position> Function(LocationSettings? locationSettings)
      onGetCurrentPosition;
  final List<LocationSettings?> recordedSettings = [];

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async =>
      lastKnownPosition;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    recordedSettings.add(locationSettings);
    return onGetCurrentPosition(locationSettings);
  }
}

void main() {
  late GeolocatorPlatform originalPlatform;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
  });

  test('passes high-accuracy LocationSettings on primary lookup', () async {
    final expected = _makePosition(latitude: 28.1845, longitude: 113.0845);
    final fake = _FakeGeolocatorPlatform(
      onGetCurrentPosition: (_) async => expected,
    );
    GeolocatorPlatform.instance = fake;

    final result = await LocationHelper.getCurrentPosition();

    expect(result, same(expected));
    expect(fake.recordedSettings, hasLength(1));
    final primarySettings = fake.recordedSettings.single;
    expect(primarySettings, isNotNull);
    expect(primarySettings!.accuracy, LocationAccuracy.best);
    expect(primarySettings.timeLimit, const Duration(seconds: 4));
  });

  test('falls back to low-accuracy LocationSettings when primary lookup fails',
      () async {
    final fallback = _makePosition(latitude: 28.1819, longitude: 113.0849);
    var attempts = 0;
    final fake = _FakeGeolocatorPlatform(
      onGetCurrentPosition: (_) async {
        attempts++;
        if (attempts == 1) {
          throw Exception('high accuracy timeout');
        }
        return fallback;
      },
    );
    GeolocatorPlatform.instance = fake;

    final result = await LocationHelper.getCurrentPosition();

    expect(result, same(fallback));
    expect(fake.recordedSettings, hasLength(2));
    expect(fake.recordedSettings[0]?.accuracy, LocationAccuracy.best);
    expect(
      fake.recordedSettings[0]?.timeLimit,
      const Duration(seconds: 4),
    );
    expect(fake.recordedSettings[1]?.accuracy, LocationAccuracy.low);
    expect(
      fake.recordedSettings[1]?.timeLimit,
      const Duration(seconds: 3),
    );
  });

  test('falls back to stale last known position when both lookups fail',
      () async {
    final stalePosition = _makePosition(
      latitude: 28.1800,
      longitude: 113.0800,
      timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
    );
    final fake = _FakeGeolocatorPlatform(
      lastKnownPosition: stalePosition,
      onGetCurrentPosition: (_) async => throw Exception('gps unavailable'),
    );
    GeolocatorPlatform.instance = fake;

    final result = await LocationHelper.getCurrentPosition();

    expect(result, same(stalePosition));
    expect(fake.recordedSettings, hasLength(2));
    expect(fake.recordedSettings[0]?.accuracy, LocationAccuracy.best);
    expect(
      fake.recordedSettings[0]?.timeLimit,
      const Duration(seconds: 4),
    );
    expect(fake.recordedSettings[1]?.accuracy, LocationAccuracy.low);
    expect(
      fake.recordedSettings[1]?.timeLimit,
      const Duration(seconds: 3),
    );
  });
}
