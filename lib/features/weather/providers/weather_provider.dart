import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contracts/weather_contracts.dart';
import '../services/weather_location_store.dart';

/// Current weather for the selected district.
///
/// The server owns source selection, official API calls, caching and fallback;
/// the App only renders the normalized snapshot.
final weatherSnapshotProvider = FutureProvider<WeatherSnapshot>((ref) async {
  final location = await ref.watch(selectedWeatherLocationProvider.future);
  final gateway = ref.watch(weatherGatewayProvider);
  return gateway.fetchWeather(adcode: location.adcode, days: 7);
});
