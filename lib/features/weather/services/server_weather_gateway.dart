import '../../../core/contracts/weather_contracts.dart';
import '../../../core/network/server_api_client.dart';

/// Weather gateway backed by `chilleast-server` (`GET /api/weather`).
class ServerWeatherGateway implements WeatherGateway {
  const ServerWeatherGateway(this._client);

  final ServerApiClient _client;

  @override
  Future<WeatherSnapshot> fetchWeather({
    String? adcode,
    String? city,
    String? district,
    int days = 3,
    bool forceRefresh = false,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/weather',
      queryParameters: {
        if (adcode != null && adcode.isNotEmpty) 'adcode': adcode,
        if (city != null && city.isNotEmpty) 'city': city,
        if (district != null && district.isNotEmpty) 'district': district,
        'days': days.clamp(1, 7),
      },
    );
    if (data is! Map) {
      throw StateError('天气服务返回了未知格式');
    }
    return WeatherSnapshot.fromJson(Map<String, dynamic>.from(data));
  }
}
