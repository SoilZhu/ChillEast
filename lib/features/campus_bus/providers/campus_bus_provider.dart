import 'dart:async';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/contracts/backup_contracts.dart';
import '../../../core/utils/coordinate_converter.dart';

enum CampusBusViewMode { both, inner, outer }

enum CampusBusMapLayer {
  tencent('腾讯地图'),
  amap('高德地图'),
  amapSatellite('高德卫星图');

  const CampusBusMapLayer(this.label);
  final String label;

  String tileUrl(int col, int row, int level, {bool dark = false}) {
    switch (this) {
      case CampusBusMapLayer.tencent:
        final server = (col + row) % 4;
        final y = (1 << level) - 1 - row;
        final style = dark ? 4 : 1;
        return 'https://rt$server.map.gtimg.com/tile?z=$level&x=$col&y=$y&styleid=$style';
      case CampusBusMapLayer.amap:
        return 'https://wprd01.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=2&style=7&x=$col&y=$row&z=$level';
      case CampusBusMapLayer.amapSatellite:
        return 'https://webst01.is.autonavi.com/appmaptile?style=6&x=$col&y=$row&z=$level';
    }
  }
}

enum CampusBusFeedStatus { loading, live, error }

@immutable
class CampusBusState {
  const CampusBusState({
    required this.viewMode,
    required this.layer,
    required this.status,
    required this.serviceHours,
    required this.vehicles,
    required this.selectedStop,
    required this.nearestStop,
    required this.originPoint,
    required this.favorites,
    this.updatedAt,
    this.focusRequestId = 0,
    this.focusPoint,
  });

  final CampusBusViewMode viewMode;
  final CampusBusMapLayer layer;
  final CampusBusFeedStatus status;
  final String serviceHours;
  final List<CampusBusVehicle> vehicles;
  final CampusBusStop selectedStop;
  final CampusBusStop nearestStop;
  final CampusBusPoint originPoint;
  final Set<String> favorites;
  final DateTime? updatedAt;
  final int focusRequestId;
  final CampusBusPoint? focusPoint;

  int? get activeLine => switch (viewMode) {
        CampusBusViewMode.inner => 0,
        CampusBusViewMode.outer => 1,
        CampusBusViewMode.both => null,
      };

  int get routeIndex => viewMode == CampusBusViewMode.outer ? 1 : 0;

  CampusBusState copyWith({
    CampusBusViewMode? viewMode,
    CampusBusMapLayer? layer,
    CampusBusFeedStatus? status,
    String? serviceHours,
    List<CampusBusVehicle>? vehicles,
    CampusBusStop? selectedStop,
    CampusBusStop? nearestStop,
    CampusBusPoint? originPoint,
    Set<String>? favorites,
    DateTime? updatedAt,
    int? focusRequestId,
    CampusBusPoint? focusPoint,
  }) {
    return CampusBusState(
      viewMode: viewMode ?? this.viewMode,
      layer: layer ?? this.layer,
      status: status ?? this.status,
      serviceHours: serviceHours ?? this.serviceHours,
      vehicles: vehicles ?? this.vehicles,
      selectedStop: selectedStop ?? this.selectedStop,
      nearestStop: nearestStop ?? this.nearestStop,
      originPoint: originPoint ?? this.originPoint,
      favorites: favorites ?? this.favorites,
      updatedAt: updatedAt ?? this.updatedAt,
      focusRequestId: focusRequestId ?? this.focusRequestId,
      focusPoint: focusPoint ?? this.focusPoint,
    );
  }
}

final campusBusGatewayProvider = Provider<CampusBusGateway>(
  (ref) => ref.watch(campusApiProvider).campusBus,
);

final campusBusGeolocatorProvider = Provider<GeolocatorPlatform>(
  (ref) => GeolocatorPlatform.instance,
);

final campusBusControllerProvider =
    AutoDisposeNotifierProvider<CampusBusController, CampusBusState>(
  CampusBusController.new,
);

class CampusBusController extends AutoDisposeNotifier<CampusBusState> {
  static const _favoritesKey = 'campus_bus_favorites';
  static const _layerKey = 'campus_bus_layer';

  late final CampusBusTracker tracker;
  final Set<int> _seenMovingBusIds = {};
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;
  bool _paused = false;
  AppLifecycleListener? _lifecycleListener;

  @override
  CampusBusState build() {
    tracker = CampusBusTracker();
    _disposed = false;
    _paused = false;

    const origin = CampusBusTracker.defaultOrigin;
    final nearest = tracker.nearestStop(origin);

    _lifecycleListener = AppLifecycleListener(
      onHide: _onPause,
      onPause: _onPause,
      onResume: _onResume,
      onShow: _onResume,
    );

    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      _lifecycleListener?.dispose();
    });

    Future.microtask(() {
      _loadPrefs();
      _resolveDeviceOrigin();
      refresh();
    });

    return CampusBusState(
      viewMode: CampusBusViewMode.both,
      layer: CampusBusMapLayer.tencent,
      status: CampusBusFeedStatus.loading,
      serviceHours: '07:00 – 21:30',
      vehicles: const [],
      selectedStop: nearest,
      nearestStop: nearest,
      originPoint: origin,
      favorites: const {},
    );
  }

  void _onPause() {
    _paused = true;
    _timer?.cancel();
  }

  void _onResume() {
    if (!_paused || _disposed) return;
    _paused = false;
    final updated = state.updatedAt;
    if (updated != null &&
        DateTime.now().difference(updated) > const Duration(seconds: 90)) {
      state = state.copyWith(
        status: CampusBusFeedStatus.loading,
        vehicles: const [],
      );
    }
    refresh();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final favs = prefs.getStringList(_favoritesKey) ?? const [];
      final layerIdx = prefs.getInt(_layerKey) ?? 0;
      final layer = (layerIdx >= 0 && layerIdx < CampusBusMapLayer.values.length)
          ? CampusBusMapLayer.values[layerIdx]
          : CampusBusMapLayer.tencent;
      state = state.copyWith(
        favorites: favs.toSet(),
        layer: layer,
      );
    } catch (_) {}
  }

  Future<void> _resolveDeviceOrigin() async {
    try {
      final geolocator = ref.read(campusBusGeolocatorProvider);
      final enabled = await geolocator.isLocationServiceEnabled();
      if (!enabled || _disposed) return;
      var permission = await geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          _disposed) {
        return;
      }
      final pos = await geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (_disposed) return;
      final converted = CoordinateConverter.wgs84ToGcj02(
        pos.latitude,
        pos.longitude,
      );
      final origin = CampusBusPoint(converted[0], converted[1]);
      // Only adopt device GPS if within ~5km of campus.
      if (CampusBusTracker.distanceMeters(
            origin,
            CampusBusTracker.mapCenter,
          ) >
          5000) {
        return;
      }
      final nearest = tracker.nearestStop(origin, line: state.routeIndex);
      final wasFollowingNearest =
          state.selectedStop.point == state.nearestStop.point;
      state = state.copyWith(
        originPoint: origin,
        nearestStop: nearest,
        selectedStop: wasFollowingNearest ? nearest : state.selectedStop,
      );
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (_busy || _paused || _disposed) return;
    _timer?.cancel();
    _busy = true;
    try {
      final gateway = ref.read(campusBusGatewayProvider);
      final snapshot = await gateway.fetchLiveGps();
      if (_disposed) return;
      final rawVehicles = tracker.process(snapshot);
      final vehicles = <CampusBusVehicle>[];
      for (final v in rawVehicles) {
        if (v.moving) {
          _seenMovingBusIds.add(v.id);
          vehicles.add(v);
        } else if (_seenMovingBusIds.contains(v.id)) {
          vehicles.add(v);
        }
      }
      state = state.copyWith(
        vehicles: List<CampusBusVehicle>.unmodifiable(vehicles),
        serviceHours: snapshot.serviceHoursText,
        status: CampusBusFeedStatus.live,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(
        vehicles: const [],
        status: CampusBusFeedStatus.error,
      );
    } finally {
      _busy = false;
      if (!_disposed && !_paused) {
        final delay = state.status == CampusBusFeedStatus.live
            ? const Duration(seconds: 3)
            : const Duration(seconds: 15);
        _timer = Timer(delay, refresh);
      }
    }
  }

  void setViewMode(CampusBusViewMode mode) {
    final routeIdx = mode == CampusBusViewMode.outer ? 1 : 0;
    final stops = tracker.routes[routeIdx].stops;
    final selected = stops.firstWhere(
      (s) => s.point == state.selectedStop.point,
      orElse: () => stops.first,
    );
    final nearest = tracker.nearestStop(state.originPoint, line: routeIdx);
    state = state.copyWith(
      viewMode: mode,
      selectedStop: selected,
      nearestStop: nearest,
    );
  }

  void selectStop(CampusBusStop stop, {bool focus = false}) {
    final stops = tracker.routes[state.routeIndex].stops;
    final matched = stops.firstWhere(
      (s) => s.point == stop.point,
      orElse: () => stop,
    );
    state = state.copyWith(
      selectedStop: matched,
      focusRequestId: focus ? state.focusRequestId + 1 : state.focusRequestId,
      focusPoint: focus ? matched.point : state.focusPoint,
    );
  }

  void selectNearestStop() {
    selectStop(state.nearestStop, focus: false);
  }

  void focusOnPoint(CampusBusPoint point) {
    state = state.copyWith(
      focusRequestId: state.focusRequestId + 1,
      focusPoint: point,
    );
  }

  Future<void> toggleFavorite() async {
    final name = state.selectedStop.name;
    final next = Set<String>.from(state.favorites);
    if (!next.add(name)) {
      next.remove(name);
    }
    state = state.copyWith(favorites: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_favoritesKey, next.toList());
      ref.read(backupDirtyNotifierProvider).markDirty();
    } catch (_) {}
  }

  Future<void> setLayer(CampusBusMapLayer layer) async {
    state = state.copyWith(layer: layer);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_layerKey, layer.index);
      ref.read(backupDirtyNotifierProvider).markDirty();
    } catch (_) {}
  }
}
