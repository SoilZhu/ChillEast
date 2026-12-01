import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic interface for rescheduling local notifications when
/// feature data (exams, homework, library reservations, etc.) changes.
abstract class NotificationRescheduler {
  Future<void> rescheduleNotifications();
}

/// Default no-op implementation used when notification scheduling is not wired.
class NoopNotificationRescheduler implements NotificationRescheduler {
  const NoopNotificationRescheduler();

  @override
  Future<void> rescheduleNotifications() async {}
}

/// Riverpod provider for [NotificationRescheduler].
///
/// Overridden in the app's root `ProviderScope` with the concrete
/// settings/scheduler implementation.
final notificationReschedulerProvider = Provider<NotificationRescheduler>((ref) {
  return const NoopNotificationRescheduler();
});

/// Feature-agnostic contract for reading/updating timetable-related settings
/// without importing `features/profile`.
abstract class TimetableSettingsContract {
  int get courseReminderMinutes;
  Future<void> setReminderMinutes(int minutes);
  Future<void> setManualFirstWeekMonday(DateTime monday);
}

/// Riverpod provider for [TimetableSettingsContract].
final timetableSettingsContractProvider =
    Provider<TimetableSettingsContract?>((ref) => null);
