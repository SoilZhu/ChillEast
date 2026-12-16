import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/weather_model.dart';
import '../services/weather_service.dart';

final weatherServiceProvider = Provider<WeatherService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return WeatherService(dio: dioClient.dio);
});

final weatherProvider = StateNotifierProvider<WeatherNotifier, WeatherData>((ref) {
  final service = ref.watch(weatherServiceProvider);
  return WeatherNotifier(service);
});

class WeatherNotifier extends StateNotifier<WeatherData> {
  final WeatherService _service;

  WeatherNotifier(this._service) : super(const WeatherData(isLoading: true)) {
    refreshWeather();
  }

  Future<void> refreshWeather({String city = '长沙'}) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final data = await _service.fetchWeather(city: city);
      state = data.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }
}
