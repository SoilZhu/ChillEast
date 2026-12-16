import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Weather location with a district-level adcode and source-specific codes.
class WeatherLocation {
  final String adcode;
  final String province;
  final String city;
  final String district;
  final String stationId;
  final String stationName;
  final String weatherCode;
  final String precision;

  const WeatherLocation({
    required this.adcode,
    required this.province,
    required this.city,
    required this.district,
    required this.stationId,
    required this.stationName,
    required this.weatherCode,
    required this.precision,
  });

  factory WeatherLocation.fromJson(Map<String, dynamic> json) {
    return WeatherLocation(
      adcode: '${json['adcode'] ?? ''}',
      province: '${json['province'] ?? ''}',
      city: '${json['city'] ?? ''}',
      district: '${json['district'] ?? ''}',
      stationId: '${json['stationId'] ?? ''}',
      stationName: '${json['stationName'] ?? ''}',
      weatherCode: '${json['weatherCode'] ?? ''}',
      precision: '${json['precision'] ?? 'city'}',
    );
  }

  Map<String, dynamic> toJson() => {
        'adcode': adcode,
        'province': province,
        'city': city,
        'district': district,
        'stationId': stationId,
        'stationName': stationName,
        'weatherCode': weatherCode,
        'precision': precision,
      };

  String get displayName {
    if (district.isEmpty || district == '市辖区' || district == '无') {
      return city;
    }
    return '$city · $district';
  }
}

class WeatherCurrent {
  final double? temperature;
  final double? feelsLike;
  final String condition;
  final int? conditionCode;
  final double? humidity;
  final String windDirection;
  final String windScale;
  final double? windSpeed;
  final double? pressure;
  final double? precipitation;

  const WeatherCurrent({
    this.temperature,
    this.feelsLike,
    required this.condition,
    this.conditionCode,
    this.humidity,
    required this.windDirection,
    required this.windScale,
    this.windSpeed,
    this.pressure,
    this.precipitation,
  });

  factory WeatherCurrent.fromJson(Map<String, dynamic> json) {
    return WeatherCurrent(
      temperature: _number(json['temperature']),
      feelsLike: _number(json['feelsLike']),
      condition: '${json['condition'] ?? ''}',
      conditionCode: _integer(json['conditionCode']),
      humidity: _number(json['humidity']),
      windDirection: '${json['windDirection'] ?? ''}',
      windScale: '${json['windScale'] ?? ''}',
      windSpeed: _number(json['windSpeed']),
      pressure: _number(json['pressure']),
      precipitation: _number(json['precipitation']),
    );
  }

  Map<String, dynamic> toJson() => {
        'temperature': temperature,
        'feelsLike': feelsLike,
        'condition': condition,
        'conditionCode': conditionCode,
        'humidity': humidity,
        'windDirection': windDirection,
        'windScale': windScale,
        'windSpeed': windSpeed,
        'pressure': pressure,
        'precipitation': precipitation,
      };
}

class WeatherDaily {
  final String date;
  final double? high;
  final double? low;
  final String dayText;
  final String nightText;
  final int? dayCode;
  final int? nightCode;
  final String dayWindDirection;
  final String dayWindScale;
  final String nightWindDirection;
  final String nightWindScale;

  const WeatherDaily({
    required this.date,
    this.high,
    this.low,
    required this.dayText,
    required this.nightText,
    this.dayCode,
    this.nightCode,
    required this.dayWindDirection,
    required this.dayWindScale,
    required this.nightWindDirection,
    required this.nightWindScale,
  });

  factory WeatherDaily.fromJson(Map<String, dynamic> json) {
    return WeatherDaily(
      date: '${json['date'] ?? ''}',
      high: _number(json['high']),
      low: _number(json['low']),
      dayText: '${json['dayText'] ?? ''}',
      nightText: '${json['nightText'] ?? ''}',
      dayCode: _integer(json['dayCode']),
      nightCode: _integer(json['nightCode']),
      dayWindDirection: '${json['dayWindDirection'] ?? ''}',
      dayWindScale: '${json['dayWindScale'] ?? ''}',
      nightWindDirection: '${json['nightWindDirection'] ?? ''}',
      nightWindScale: '${json['nightWindScale'] ?? ''}',
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'high': high,
        'low': low,
        'dayText': dayText,
        'nightText': nightText,
        'dayCode': dayCode,
        'nightCode': nightCode,
        'dayWindDirection': dayWindDirection,
        'dayWindScale': dayWindScale,
        'nightWindDirection': nightWindDirection,
        'nightWindScale': nightWindScale,
      };
}

class WeatherAlarm {
  final String id;
  final String title;
  final String type;
  final String level;
  final String description;
  final String effective;

  const WeatherAlarm({
    required this.id,
    required this.title,
    required this.type,
    required this.level,
    required this.description,
    required this.effective,
  });

  factory WeatherAlarm.fromJson(Map<String, dynamic> json) {
    return WeatherAlarm(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      type: '${json['type'] ?? ''}',
      level: '${json['level'] ?? ''}',
      description: '${json['description'] ?? ''}',
      effective: '${json['effective'] ?? ''}',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'level': level,
        'description': description,
        'effective': effective,
      };
}

class WeatherSnapshot {
  final WeatherLocation location;
  final WeatherCurrent current;
  final List<WeatherDaily> daily;
  final List<WeatherAlarm> alarms;
  final DateTime? updatedAt;
  final String source;
  final bool stale;
  final bool forecastAvailable;

  const WeatherSnapshot({
    required this.location,
    required this.current,
    required this.daily,
    required this.alarms,
    this.updatedAt,
    required this.source,
    required this.stale,
    required this.forecastAvailable,
  });

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    return WeatherSnapshot(
      location: WeatherLocation.fromJson(
        Map<String, dynamic>.from(json['location'] as Map? ?? const {}),
      ),
      current: WeatherCurrent.fromJson(
        Map<String, dynamic>.from(json['current'] as Map? ?? const {}),
      ),
      daily: (json['daily'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => WeatherDaily.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      alarms: (json['alarms'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => WeatherAlarm.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}'),
      source: '${json['source'] ?? ''}',
      stale: json['stale'] == true,
      forecastAvailable: json['forecastAvailable'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'location': location.toJson(),
        'current': current.toJson(),
        'daily': daily.map((e) => e.toJson()).toList(),
        'alarms': alarms.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt?.toIso8601String(),
        'source': source,
        'stale': stale,
        'forecastAvailable': forecastAvailable,
      };
}

abstract interface class WeatherGateway {
  Future<WeatherSnapshot> fetchWeather({
    String? adcode,
    String? city,
    String? district,
    int days = 3,
    bool forceRefresh = false,
  });
}

/// Default is unavailable; the app composition root overrides this with the
/// WebView/API weather adapter.
final weatherGatewayProvider = Provider<WeatherGateway>((ref) {
  return const UnavailableWeatherGateway();
});

class UnavailableWeatherGateway implements WeatherGateway {
  const UnavailableWeatherGateway();

  @override
  Future<WeatherSnapshot> fetchWeather({
    String? adcode,
    String? city,
    String? district,
    int days = 3,
    bool forceRefresh = false,
  }) {
    throw StateError('WeatherGateway has not been configured');
  }
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? _integer(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
