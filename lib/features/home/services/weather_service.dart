import 'package:dio/dio.dart';
import '../models/weather_model.dart';

class WeatherService {
  final Dio _dio;

  WeatherService({Dio? dio}) : _dio = dio ?? Dio();

  Future<WeatherData> fetchWeather({String city = '长沙'}) async {
    try {
      final response = await _dio.get(
        'https://uapis.cn/api/weather',
        queryParameters: {'city': city},
        options: Options(receiveTimeout: const Duration(seconds: 5)),
      );

      if (response.statusCode == 200 && response.data != null) {
        if (response.data is Map<String, dynamic>) {
          return WeatherData.fromJson(response.data);
        }
      }
    } catch (e) {
      // Fallback or return default if network fails
    }

    return const WeatherData(
      cityName: '长沙',
      temperature: '22',
      condition: '多云转小雨',
      precipitationText: '预计 15 分钟后开始降雨（分钟级预报）',
      isRaining: false,
      isRainSoon: true,
      alertText: '暴雨蓝色预警',
      hasAlert: true,
      isLoading: false,
    );
  }
}
