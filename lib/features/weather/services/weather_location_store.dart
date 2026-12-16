import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/contracts/weather_contracts.dart';

const String _locationAsset = 'assets/data/weather_locations.json';
const String _selectedAdcodeKey = 'weather_selected_adcode';
const String _defaultAdcode = '430102'; // 长沙市芙蓉区

Future<List<WeatherLocation>> loadWeatherLocations() async {
  final raw = await rootBundle.loadString(_locationAsset);
  final decoded = jsonDecode(raw);
  final list = decoded is Map ? decoded['locations'] : null;
  if (list is! List) return const [];
  return list
      .whereType<Map>()
      .map((item) => WeatherLocation.fromJson(Map<String, dynamic>.from(item)))
      .toList(growable: false);
}

/// Resolve a location for fallback sources that do not have a Riverpod Ref.
Future<WeatherLocation> resolveWeatherLocationAsset({
  String? adcode,
  String? city,
  String? district,
}) async {
  final locations = await loadWeatherLocations();
  final ad = adcode?.trim() ?? '';
  if (ad.isNotEmpty) {
    final byAdcode = locations.where((location) => location.adcode == ad);
    if (byAdcode.isNotEmpty) return byAdcode.first;
  }
  final wantedCity = city?.trim() ?? '';
  final wantedDistrict = district?.trim() ?? '';
  final matches = locations.where((location) {
    final cityOk = wantedCity.isEmpty ||
        location.city.contains(wantedCity) ||
        wantedCity.contains(location.city);
    final districtOk = wantedDistrict.isEmpty ||
        location.district.contains(wantedDistrict) ||
        wantedDistrict.contains(location.district);
    return cityOk && districtOk;
  });
  if (matches.isNotEmpty) return matches.first;
  return defaultWeatherLocation(locations);
}

final weatherLocationsProvider = FutureProvider<List<WeatherLocation>>((ref) async {
  return loadWeatherLocations();
});

final selectedWeatherLocationProvider =
    FutureProvider<WeatherLocation>((ref) async {
  final locations = await ref.watch(weatherLocationsProvider.future);
  final prefs = await SharedPreferences.getInstance();
  final savedAdcode = prefs.getString(_selectedAdcodeKey);
  final preferred = savedAdcode != null && savedAdcode.isNotEmpty
      ? savedAdcode
      : _defaultAdcode;
  return locations.firstWhere(
    (location) => location.adcode == preferred,
    orElse: () => locations.firstWhere(
      (location) => location.adcode == _defaultAdcode,
      orElse: () => locations.first,
    ),
  );
});

Future<void> saveWeatherLocation(WeatherLocation location) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_selectedAdcodeKey, location.adcode);
}

WeatherLocation defaultWeatherLocation(List<WeatherLocation> locations) {
  return locations.firstWhere(
    (location) => location.adcode == _defaultAdcode,
    orElse: () => locations.first,
  );
}
