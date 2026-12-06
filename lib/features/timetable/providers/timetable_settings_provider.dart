import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/timetable_storage.dart';

/// Overridable hook to trigger global notification rescheduling without
/// importing `features/profile`.
final timetableRescheduleNotificationsProvider =
    Provider<Future<void> Function()?>((ref) => null);

class TimetableDisplaySettings {
  final bool autoSyncEnabled;
  final String? manualFirstWeekMondayIso;
  final bool showEndTime;

  const TimetableDisplaySettings({
    this.autoSyncEnabled = true,
    this.manualFirstWeekMondayIso,
    this.showEndTime = false,
  });

  TimetableDisplaySettings copyWith({
    bool? autoSyncEnabled,
    String? manualFirstWeekMondayIso,
    bool? showEndTime,
  }) {
    return TimetableDisplaySettings(
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      manualFirstWeekMondayIso:
          manualFirstWeekMondayIso ?? this.manualFirstWeekMondayIso,
      showEndTime: showEndTime ?? this.showEndTime,
    );
  }
}

final timetableDisplaySettingsProvider =
    NotifierProvider<TimetableDisplaySettingsNotifier, TimetableDisplaySettings>(
  TimetableDisplaySettingsNotifier.new,
);

class TimetableDisplaySettingsNotifier
    extends Notifier<TimetableDisplaySettings> {
  static const String timetableShowEndTimeKey = 'timetable_show_end_time';

  @override
  TimetableDisplaySettings build() {
    Future.microtask(reload);
    return const TimetableDisplaySettings();
  }

  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    final autoSync = prefs.getBool(TimetableStorage.autoSyncKey) ?? true;
    final manualMonday =
        prefs.getString(TimetableStorage.manualFirstWeekMondayKey);
    final showEndTime = prefs.getBool(timetableShowEndTimeKey) ?? false;
    state = TimetableDisplaySettings(
      autoSyncEnabled: autoSync,
      manualFirstWeekMondayIso: manualMonday,
      showEndTime: showEndTime,
    );
  }
}
