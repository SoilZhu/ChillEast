import '../models/sunshine_models.dart';

/// Pure-Dart gateway interface for the Sunshine Service platform (`sun.hunau.edu.cn`).
abstract interface class SunshineGateway {
  /// Fetches overall ticket statistics.
  Future<SunshineStatistics> fetchStatistics();

  /// Fetches the public/user letter list.
  Future<List<SunshineLetter>> fetchLetters();

  /// Fetches detailed information for a specific ticket [id].
  Future<SunshineTicketDetail> fetchTicketDetail(String id);

  /// Fetches current user identity and available departments for submission.
  Future<SunshineFormData> fetchForm();

  /// Submits a new letter/appeal. Does not automatically retry writes.
  Future<String> submit({
    required SunshineIdentity identity,
    required SunshineDepartment department,
    required String type,
    required String title,
    required String content,
    required String phone,
    required String email,
    required String finishTime,
  });
}
