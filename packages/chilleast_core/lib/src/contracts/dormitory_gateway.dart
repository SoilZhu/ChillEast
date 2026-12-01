import '../models/dormitory_models.dart';

/// Pure-Dart gateway interface for student dormitory and bed queries.
abstract interface class DormitoryGateway {
  /// Reads locally cached dormitory info, if available.
  Future<DormitoryInfo?> getCachedDormitoryInfo();

  /// Persists [info] into local cache.
  Future<void> saveCachedDormitoryInfo(DormitoryInfo info);

  /// Clears cached dormitory info.
  Future<void> clearCache();

  /// Fetches dormitory info from `gy.hunau.edu.cn`, authenticating if needed.
  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false});
}
