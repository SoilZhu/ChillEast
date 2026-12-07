import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/host_ports_adapters.dart';

export 'package:chilleast_core/chilleast_core.dart' show ServerApiClient;

const String kDefaultServerBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: ServerApiClient.defaultBaseUrl,
);

final serverApiClientProvider = Provider<ServerApiClient>((ref) {
  return ServerApiClient(
    baseUrl: kDefaultServerBaseUrl,
    keyValueStore: ref.watch(keyValueStoreProvider),
    logger: ref.watch(campusLoggerProvider),
  );
});
