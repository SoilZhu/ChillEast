import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/contracts/weather_contracts.dart';

void main() {
  test('parses a server weather snapshot', () {
    final snapshot = WeatherSnapshot.fromJson({
      'location': {
        'adcode': '430104',
        'province': '湖南省',
        'city': '长沙市',
        'district': '岳麓区',
        'stationId': 'P5599',
        'stationName': '湘江新区',
        'weatherCode': '101250109',
        'precision': 'district',
      },
      'current': {
        'temperature': 1.1,
        'feelsLike': -2.0,
        'condition': '冻雨',
        'conditionCode': 19,
        'humidity': 92,
        'windDirection': '北风',
        'windScale': '3级',
        'windSpeed': 3.1,
        'pressure': 1015,
        'precipitation': 0,
      },
      'daily': [
        {
          'date': '2026-12-16',
          'high': 1,
          'low': -2,
          'dayText': '冻雨',
          'nightText': '小雨',
          'dayCode': 19,
          'nightCode': 7,
          'dayWindDirection': '北风',
          'dayWindScale': '3级',
          'nightWindDirection': '北风',
          'nightWindScale': '微风',
        },
      ],
      'alarms': [
        {
          'id': 'a1',
          'title': '道路结冰黄色预警',
          'type': '道路结冰',
          'level': '黄色',
          'description': '注意防滑',
          'effective': '2026-12-16T07:07:00.000Z',
        },
      ],
      'updatedAt': '2026-12-16T10:00:00.000Z',
      'source': 'weather.com.cn',
      'stale': false,
      'forecastAvailable': true,
    });

    expect(snapshot.location.displayName, '长沙市 · 岳麓区');
    expect(snapshot.current.temperature, 1.1);
    expect(snapshot.current.conditionCode, 19);
    expect(snapshot.daily, hasLength(1));
    expect(snapshot.daily.first.high, 1);
    expect(snapshot.alarms, hasLength(1));
    expect(snapshot.forecastAvailable, isTrue);
    expect(snapshot.toJson()['source'], 'weather.com.cn');
  });
}
