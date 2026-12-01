import '../models/leave_models.dart';

/// Pure-Dart gateway interface for XGXT student leave requests (`xgxt.hunau.edu.cn`).
abstract interface class LeaveGateway {
  /// Fetches leave type dictionary items.
  Future<List<LeaveDictItem>> fetchTypes();

  /// Fetches the 3-level province/city/county region tree.
  Future<List<RegionNode>> fetchRegions();

  /// Calculates leave duration between [start] and [end] (`yyyy-MM-dd HH:mm`).
  Future<LeaveDuration> calculate(String start, String end);

  /// Fetches student leave records.
  Future<List<LeaveRecord>> fetchList();

  /// Fetches details for a single leave record by [id].
  Future<LeaveDetail> fetchRecord(String id);

  /// Submits a leave application with optional attachment bytes.
  Future<void> submit({
    required Map<String, String> fields,
    List<int>? attachmentBytes,
    String? attachmentFilename,
  });

  /// Deletes (cancels) a pending leave record by [id].
  Future<void> delete(String id);
}
