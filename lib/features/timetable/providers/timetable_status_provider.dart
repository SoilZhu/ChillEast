import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/timetable_storage.dart';

class TimetableSyncInProgressNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setInProgress(bool value) => state = value;
}

/// 标记是否正在执行后台静默课表同步
final timetableSyncInProgressProvider =
    NotifierProvider<TimetableSyncInProgressNotifier, bool>(
  TimetableSyncInProgressNotifier.new,
);

final timetableStatusProvider =
    NotifierProvider<TimetableStatusNotifier, bool>(
  TimetableStatusNotifier.new,
);

class TimetableStatusNotifier extends Notifier<bool> {
  @override
  bool build() {
    Future.microtask(checkStatus);
    return false;
  }

  Future<void> checkStatus({bool forceNotify = false}) async {
    final storage = TimetableStorage();
    final has = await storage.hasLocalTimetable();
    final courses = await storage.readCourseList();
    final nextState = has && courses.isNotEmpty;
    if (forceNotify && state == nextState) {
      state = !nextState;
    }
    state = nextState;
  }

  Future<void> refresh() async {
    await checkStatus(forceNotify: true);
  }
}
