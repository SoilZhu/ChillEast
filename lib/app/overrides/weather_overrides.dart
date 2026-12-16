import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contracts/weather_contracts.dart';
import '../../core/network/server_api_client.dart';
import '../../features/weather/services/server_weather_gateway.dart';
import '../../features/weather/services/weather_webview_fallback.dart';

List<Override> buildWeatherOverrides() {
  return [
    weatherGatewayProvider.overrideWith(
      (ref) => ResilientWeatherGateway(
        primary: ServerWeatherGateway(ref.watch(serverApiClientProvider)),
        fallback: const WeatherWebViewFallback(),
      ),
    ),
  ];
}
