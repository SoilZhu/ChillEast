class WeatherData {
  final String cityName;
  final String temperature;
  final String condition;
  final String precipitationText;
  final bool isRaining;
  final bool isRainSoon;
  final String alertText;
  final bool hasAlert;
  final bool isLoading;
  final String? errorMessage;

  const WeatherData({
    this.cityName = '长沙',
    this.temperature = '--',
    this.condition = '未知',
    this.precipitationText = '',
    this.isRaining = false,
    this.isRainSoon = false,
    this.alertText = '',
    this.hasAlert = false,
    this.isLoading = false,
    this.errorMessage,
  });

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic> ? json['data'] : json;
    final city = data['city'] ?? data['location'] ?? '长沙';
    final temp = data['temperature']?.toString() ?? data['temp']?.toString() ?? '--';
    final cond = data['weather'] ?? data['condition'] ?? data['text'] ?? '晴';
    final precip = data['precipitation'] ?? data['rain_forecast'] ?? data['precip_text'] ?? '';
    final isRain = data['is_raining'] == true || (precip.toString().contains('雨') && !precip.toString().contains('无'));
    final isRainSoon = data['is_rain_soon'] == true || precip.toString().contains('即将下雨') || precip.toString().contains('分钟后') || precip.toString().contains('分钟级');
    final alert = data['alert'] ?? data['warning'] ?? '';
    final hasAlert = alert.toString().isNotEmpty;

    return WeatherData(
      cityName: city.toString(),
      temperature: temp.toString(),
      condition: cond.toString(),
      precipitationText: precip.toString(),
      isRaining: isRain,
      isRainSoon: isRainSoon,
      alertText: alert.toString(),
      hasAlert: hasAlert,
      isLoading: false,
    );
  }

  WeatherData copyWith({
    String? cityName,
    String? temperature,
    String? condition,
    String? precipitationText,
    bool? isRaining,
    bool? isRainSoon,
    String? alertText,
    bool? hasAlert,
    bool? isLoading,
    String? errorMessage,
  }) {
    return WeatherData(
      cityName: cityName ?? this.cityName,
      temperature: temperature ?? this.temperature,
      condition: condition ?? this.condition,
      precipitationText: precipitationText ?? this.precipitationText,
      isRaining: isRaining ?? this.isRaining,
      isRainSoon: isRainSoon ?? this.isRainSoon,
      alertText: alertText ?? this.alertText,
      hasAlert: hasAlert ?? this.hasAlert,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
