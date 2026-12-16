import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'overrides/core_contract_overrides.dart';
import 'overrides/feature_hook_overrides.dart';
import 'overrides/home_overrides.dart';
import 'overrides/profile_overrides.dart';
import 'overrides/weather_overrides.dart';

export 'overrides/core_contract_overrides.dart'
    show AppCloudBackupHook, appCloudSessionRelogin;
export 'overrides/profile_overrides.dart' show AppCloudBackupSerializer;

/// Builds all root [ProviderScope] overrides connecting decoupled core contracts
/// and feature hooks across `lib/features/*`.
List<Override> buildAppProviderOverrides() {
  return [
    ...buildCoreContractOverrides(),
    ...buildProfileOverrides(),
    ...buildFeatureHookOverrides(),
    ...buildHomeOverrides(),
    ...buildWeatherOverrides(),
  ];
}
