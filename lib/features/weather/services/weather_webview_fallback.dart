import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/contracts/weather_contracts.dart';
import 'weather_location_store.dart';

/// Last-resort fallback for mobile: load China Weather Network's public data
/// script in a hidden WebView and normalize its DOM/global variables.
class WeatherWebViewFallback implements WeatherGateway {
  const WeatherWebViewFallback();

  static const String _extractScript = '''
    JSON.stringify({
      cityDZ: typeof cityDZ !== 'undefined' ? cityDZ : null,
      alarmDZ: typeof alarmDZ !== 'undefined' ? alarmDZ : null,
      dataSK: typeof dataSK !== 'undefined' ? dataSK : null,
      fc: typeof fc !== 'undefined' ? fc : null
    })
  ''';

  @override
  Future<WeatherSnapshot> fetchWeather({
    String? adcode,
    String? city,
    String? district,
    int days = 3,
    bool forceRefresh = false,
  }) async {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
      throw UnsupportedError('当前平台不支持天气 WebView 兜底');
    }
    final location = await resolveWeatherLocationAsset(
      adcode: adcode,
      city: city,
      district: district,
    );
    final url =
        'http://d1.weather.com.cn/weather_index/${location.weatherCode}.html';
    final completer = Completer<String>();
    HeadlessInAppWebView? webView;
    Timer? timeout;

    try {
      webView = HeadlessInAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(url)),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          domStorageEnabled: true,
          cacheEnabled: false,
          clearSessionCache: true,
          userAgent:
              'Mozilla/5.0 (Linux; Android 10; Pixel 4) AppleWebKit/537.36 '
              'Chrome/120.0 Mobile Safari/537.36',
        ),
        onLoadStop: (controller, _) async {
          try {
            final data =
                await controller.evaluateJavascript(source: _extractScript);
            if (data != null && data.toString().trim().isNotEmpty) {
              if (!completer.isCompleted) completer.complete(data.toString());
            }
          } catch (error) {
            if (!completer.isCompleted) completer.completeError(error);
          }
        },
      );
      await webView.run();
      timeout = Timer(const Duration(seconds: 20), () {
        if (!completer.isCompleted) {
          completer.completeError(TimeoutException('天气 WebView 兜底超时'));
        }
      });
      final raw = await completer.future;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw StateError('天气 WebView 返回了未知格式');
      }
      return _parseWeatherCom(
        Map<String, dynamic>.from(decoded),
        location,
        days,
      );
    } finally {
      timeout?.cancel();
      webView?.dispose();
    }
  }

  WeatherSnapshot _parseWeatherCom(
    Map<String, dynamic> raw,
    WeatherLocation location,
    int days,
  ) {
    final dataSK = _map(raw['dataSK']);
    final cityDZ = _map(raw['cityDZ']);
    final weatherInfo = _map(cityDZ['weatherinfo']);
    final fc = _map(raw['fc']);
    final fcList = (fc['f'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final forecast = fcList.take(days.clamp(1, 7)).toList();
    final dayRows = forecast
        .map((item) => WeatherDaily(
              date: _dateFromMonthDay('${item['fi'] ?? ''}'),
              high: _number(item['fc']),
              low: _number(item['fd']),
              dayText: _conditionText(_int(item['fa'])),
              nightText: _conditionText(_int(item['fb'])),
              dayCode: _int(item['fa']),
              nightCode: _int(item['fb']),
              dayWindDirection: '${item['fe'] ?? ''}',
              dayWindScale: '${item['fg'] ?? ''}',
              nightWindDirection: '${item['ff'] ?? ''}',
              nightWindScale: '${item['fh'] ?? ''}',
            ))
        .toList();
    final alarmRows = (raw['alarmDZ'] is Map
            ? (_map(raw['alarmDZ'])['w'] as List? ?? const [])
            : const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .map((item) => WeatherAlarm(
              id: '${item['w10'] ?? ''}',
              title: '${item['w13'] ?? item['w5'] ?? ''}',
              type: '${item['w5'] ?? ''}',
              level: '${item['w7'] ?? ''}',
              description: '${item['w9'] ?? ''}',
              effective: '${item['w8'] ?? ''}',
            ))
        .toList();

    final temperature = _number(dataSK['temp']);
    final conditionCode = _parseWeatherCode('${dataSK['weathercode'] ?? ''}');
    final condition = '${dataSK['weather'] ?? weatherInfo['weather'] ?? ''}';
    final today = dayRows.isEmpty ? null : dayRows.first;

    return WeatherSnapshot(
      location: location,
      current: WeatherCurrent(
        temperature: temperature,
        condition: condition,
        conditionCode: conditionCode,
        humidity: _percent(dataSK['SD']),
        windDirection: '${dataSK['WD'] ?? ''}',
        windScale: '${dataSK['WS'] ?? ''}',
        pressure: _number(dataSK['qy']),
        precipitation: _number(dataSK['rain']),
      ),
      daily: dayRows,
      alarms: alarmRows,
      updatedAt: _parseUpdateTime(dataSK),
      source: 'weather.com.cn',
      stale: false,
      forecastAvailable: dayRows.isNotEmpty && (today?.date.isNotEmpty ?? false),
    );
  }
}

/// Tries the server API first and uses the WebView fallback only when the
/// primary gateway fails on a supported mobile platform.
class ResilientWeatherGateway implements WeatherGateway {
  const ResilientWeatherGateway({
    required this.primary,
    required this.fallback,
  });

  final WeatherGateway primary;
  final WeatherGateway fallback;

  @override
  Future<WeatherSnapshot> fetchWeather({
    String? adcode,
    String? city,
    String? district,
    int days = 3,
    bool forceRefresh = false,
  }) async {
    try {
      return await primary.fetchWeather(
        adcode: adcode,
        city: city,
        district: district,
        days: days,
        forceRefresh: forceRefresh,
      );
    } catch (primaryError) {
      if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
        rethrow;
      }
      try {
        return await fallback.fetchWeather(
          adcode: adcode,
          city: city,
          district: district,
          days: days,
          forceRefresh: forceRefresh,
        );
      } catch (_) {
        throw primaryError;
      }
    }
  }
}

Map<String, dynamic> _map(Object? value) {
  return value is Map
      ? Map<String, dynamic>.from(value)
      : <String, dynamic>{};
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? _int(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _percent(Object? value) {
  final raw = '${value ?? ''}'.replaceAll('%', '').trim();
  return double.tryParse(raw);
}

int? _parseWeatherCode(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? null : int.tryParse(digits);
}

String _dateFromMonthDay(String value) {
  final parts = value.split('/');
  if (parts.length != 2) return value;
  final month = int.tryParse(parts[0]);
  final day = int.tryParse(parts[1]);
  if (month == null || day == null) return value;
  final now = DateTime.now();
  final date = DateTime(now.year, month, day);
  // The weather script only carries month/day. If it is far behind the current
  // month it belongs to next year (e.g. January viewed in late December).
  final normalized =
      date.month < now.month - 6 ? DateTime(now.year + 1, month, day) : date;
  return '${normalized.year}-${normalized.month.toString().padLeft(2, '0')}-'
      '${normalized.day.toString().padLeft(2, '0')}';
}

DateTime? _parseUpdateTime(Map<String, dynamic> dataSK) {
  final time = '${dataSK['time'] ?? ''}'.trim();
  final date = '${dataSK['date'] ?? ''}'.trim();
  if (date.isNotEmpty && time.isNotEmpty) {
    return DateTime.tryParse('${date.replaceAll('/', '-')} $time');
  }
  if (time.isNotEmpty) {
    final now = DateTime.now();
    final parts = time.split(':');
    if (parts.length == 2) {
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour != null && minute != null) {
        return DateTime(now.year, now.month, now.day, hour, minute);
      }
    }
  }
  return null;
}

String _conditionText(int? code) {
  return const {
    0: '晴',
    1: '多云',
    2: '阴',
    3: '阵雨',
    4: '雷阵雨',
    5: '雷阵雨伴有冰雹',
    6: '雨夹雪',
    7: '小雨',
    8: '中雨',
    9: '大雨',
    10: '暴雨',
    11: '大暴雨',
    12: '特大暴雨',
    13: '阵雪',
    14: '小雪',
    15: '中雪',
    16: '大雪',
    17: '暴雪',
    18: '雾',
    19: '冻雨',
    20: '沙尘暴',
    29: '浮尘',
    30: '扬沙',
    31: '强沙尘暴',
    53: '霾',
  }[code] ?? '暂无';
}
