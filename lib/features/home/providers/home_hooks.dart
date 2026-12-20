import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/home_feed_models.dart';

/// Signature for navigating to a route from the home feed, optionally
/// highlighting the triggering item via [id] in split-screen mode.
typedef HomeNavigateCallback = void Function(
  String routePath, {
  Object? extra,
  String? id,
});

/// Overridable provider building an embedded detail widget for tablet
/// split-screen mode (wired to `AppRouteRegistry` in `lib/app/`).
final homeEmbeddedBuilderProvider =
    Provider<Widget? Function(String routePath, Object? extra)?>(
  (ref) => null,
);

/// Overridable provider supplying the 4 non-home tab widgets for [MainScaffold]'s
/// fallback `TabBarView` when `StatefulNavigationShell` is not provided.
final homeTabWidgetsProvider = Provider<List<Widget>?>((ref) => null);

/// Cloud backup sync trigger on app pause/background.
final homeSyncCloudBackupProvider =
    Provider<Future<void> Function()?>((ref) => null);

/// Lightweight cloud backup check on app resume (pulls only if remote is newer).
final homePullCloudBackupIfNeededProvider =
    Provider<Future<void> Function()?>((ref) => null);

/// Reads the last seen onboarding/cloud-sync guide version.
final homeGetLastSeenGuideVersionProvider =
    Provider<Future<int> Function(String key)?>((ref) => null);

/// Whether the cloud-sync prompt is already pending.
final homeCloudSyncPromptPendingProvider = Provider<bool>((ref) => false);

/// Pre-warms the campus card payment code cache.
final homePrewarmPaymentCodeProvider =
    Provider<Future<void> Function()?>((ref) => null);

/// Resolves the campus card home URL for the `campus_card` quick action.
final homeCampusCardUrlProvider = Provider<String Function()?>((ref) => null);

/// Resolves the Wanxiao keychain entry URL (via Chaoxing UA 302 pre-resolve)
/// and platform-matched Wanxiao User-Agent for the `keychain` quick action.
final homeKeychainLaunchProvider =
    Provider<Future<({String url, String userAgent})?> Function()?>((ref) => null);

/// Refreshes detail caches in split-screen mode.
final homeRefreshDetailCachesProvider =
    Provider<void Function()?>((ref) => null);

/// Incremented when timetable status changes (triggers preview reload).
final homeTimetableStatusTickProvider = Provider<int>((ref) => 0);

/// Refreshes all home feed data sources (pull-to-refresh).
final homeRefreshAllFeedsProvider =
    Provider<Future<void> Function()?>((ref) => null);

/// Appearance configuration for home quick actions and feed ordering.
final homeAppearanceConfigProvider = Provider<HomeAppearanceConfig>(
  (ref) => const HomeAppearanceConfig(),
);

/// Loads today's/tomorrow's timetable preview courses.
final homeTimetablePreviewLoaderProvider =
    Provider<Future<HomeTimetablePreviewData> Function()?>((ref) => null);

/// External feed data providers (wired in `lib/app/`).
final homeExamsProvider = Provider<AsyncValue<List<HomeExamItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeHomeworksProvider = Provider<AsyncValue<List<HomeHomeworkItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeLibraryReservesProvider =
    Provider<AsyncValue<List<HomeLibraryReserveItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeLeavesProvider = Provider<AsyncValue<List<HomeLeaveItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeRepairsProvider = Provider<AsyncValue<List<HomeRepairItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeEhallOrdersProvider =
    Provider<AsyncValue<List<HomeEhallOrderItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeQuestionnairesProvider =
    Provider<AsyncValue<List<HomeQuestionnaireItem>>>(
  (ref) => const AsyncValue.data([]),
);

final homeBalanceProvider = Provider<HomeBalanceData>(
  (ref) => const HomeBalanceData(),
);

/// Library seat action hooks for [HomeLibrarySeatSection].
final homeLibrarySignInProvider =
    Provider<Future<bool> Function(HomeLibraryReserveItem)?>(
  (ref) => null,
);

final homeLibrarySignBackProvider =
    Provider<Future<bool> Function(HomeLibraryReserveItem)?>(
  (ref) => null,
);

final homeLibraryCancelProvider =
    Provider<Future<bool> Function(int reserveId)?>(
  (ref) => null,
);

typedef HomeSemesterStatus = ({int? currentWeek, String? semesterKey});

/// Resolves the current academic week and semester key (`yyyy-MM-dd` of
/// `firstWeekMonday`) for the semester report banner.
final homeSemesterStatusProvider = FutureProvider<HomeSemesterStatus>(
  (ref) async => (currentWeek: null, semesterKey: null),
);
