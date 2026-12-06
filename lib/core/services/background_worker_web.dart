const String kRescheduleTaskUnique = 'chilleast_reschedule_periodic';
const String kRescheduleTaskName = 'rescheduleNotifications';

/// Web no-op stub for [BackgroundWorker].
class BackgroundWorker {
  static void setRescheduleForTest(Future<void> Function()? action) {}

  static Future<bool> initialize(Function callbackDispatcher) async => false;

  static Future<void> ensurePeriodicReschedule() async {}

  static Future<void> cancelAll() async {}
}
