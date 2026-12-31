import 'dart:async';
import 'dart:convert';
import '../platform/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import 'course_live_service.dart';
import 'flyme_live_service.dart';

final liveSchedulerProvider = Provider<LiveScheduler>((ref) {
  return LiveScheduler(
    courseLiveService: ref.watch(courseLiveServiceProvider),
    flymeLiveService: ref.watch(flymeLiveServiceProvider),
  );
});

/// 一次“课前/考试前/预约前/截止前倒计时”窗口：[start - leadMin, start)。
class LiveWindow {
  final int id;
  final String kind; // 'course' | 'library' | 'exam' | 'homework'
  final String name;
  final String location;
  final DateTime start;
  final int leadMin;

  LiveWindow({
    required this.id,
    required this.kind,
    required this.name,
    required this.location,
    required this.start,
    required this.leadMin,
  });

  DateTime get windowStart => start.subtract(Duration(minutes: leadMin));
}

/// 实时卡调度器。
///
/// - 前台/进程存活：30s tick + resume 即时对账，发卡/按分钟更新/到点撤卡。
/// - 进程被杀：靠原生精确闹钟（live_alarm 通道，Dart 算好窗口一次性编排，
///   事件持久化在原生侧，开机/覆盖安装后自动重建）。
/// - 通道由开关快照决定：flyme 开 → 走 Flyme，否则走 AOSP。
class LiveScheduler {
  LiveScheduler({
    CourseLiveService? courseLiveService,
    FlymeLiveService? flymeLiveService,
  })  : _courseLiveService = courseLiveService ?? CourseLiveService(),
        _flymeLiveService = flymeLiveService ?? const FlymeLiveService();

  LiveScheduler.withDeps({
    CourseLiveService? courseLiveService,
    FlymeLiveService? flymeLiveService,
  }) : this(
          courseLiveService: courseLiveService,
          flymeLiveService: flymeLiveService,
        );

  final CourseLiveService _courseLiveService;
  final FlymeLiveService _flymeLiveService;

  /// Feature-layer hook for collecting upcoming course, exam, homework & library countdown windows.
  /// Wired at app startup so `core/services/` stays independent of `features/`.
  static Future<List<LiveWindow>> Function(
    DateTime now,
    int reminderMin,
    int libMin,
    double hwHours,
    String hwMode,
  )? windowCollector;

  static const MethodChannel _alarmChannel = MethodChannel('live_alarm');

  // 与 SettingsNotifier 保持一致的 key（各自定义一份，避免循环引用）
  static const String _kCourseLive = 'course_live_enabled';
  static const String _kFlymeLive = 'flyme_live_enabled';
  static const String _kReminder = 'course_reminder_minutes';
  static const String _kLibReminder = 'library_reminder_minutes';
  static const String _kHwReminder = 'homework_reminder_hours';
  static const String _kHwMode = 'homework_reminder_mode';
  static const String _kHwRepeatEnabled = 'homework_repeat_enabled';

  String _resolveHwMode(SharedPreferences prefs) {
    final stored = prefs.getString(_kHwMode);
    if (stored == 'follow_course' || stored == 'repeat' || stored == 'once') {
      return stored!;
    }
    return (prefs.getBool(_kHwRepeatEnabled) ?? false)
        ? 'repeat'
        : 'follow_course';
  }

  Future<AppLocalizations> getL10n() => _getL10n();

  Future<AppLocalizations> _getL10n() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('app_language_code');
      if (code != null && code != 'system') {
        return lookupAppLocalizations(Locale(code));
      }
    } catch (_) {}
    try {
      final platformLocale = WidgetsBinding.instance.platformDispatcher.locale;
      return lookupAppLocalizations(platformLocale);
    } catch (_) {
      return lookupAppLocalizations(const Locale('zh'));
    }
  }

  bool _started = false;
  _ResumeObserver? _observer;

  /// App 启动后调用一次（main.dart），幂等。
  void start() {
    if (kIsWeb || _started) return;
    try {
      if (!AppPlatform.isAndroid) return;
    } catch (_) {
      return;
    }
    _started = true;
    _observer = _ResumeObserver(() => tick());
    try {
      WidgetsBinding.instance.addObserver(_observer!);
    } catch (_) {}
    // Timer 随进程生命周期存在，单例常驻无需持有/取消
    Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(tick().catchError((_) {}));
    });
    unawaited(sync().catchError((_) {}));
  }

  /// 全量同步：重算窗口 → 原生闹钟全量替换 → 立即对账一次。
  /// 在课表/预约/开关变化后调用（SettingsNotifier._doRescheduleNotifications 末尾）。
  Future<void> sync() async {
    if (kIsWeb) return;
    if (!AppPlatform.isAndroid) return;
    final prefs = await SharedPreferences.getInstance();
    final channel = _channelOf(prefs);
    final now = DateTime.now();
    final reminderMin = prefs.getInt(_kReminder) ?? 0;
    final libMin = prefs.getInt(_kLibReminder) ?? 0;
    final hwHours = prefs.getDouble(_kHwReminder) ?? 0;
    final hwMode = _resolveHwMode(prefs);
    final windows =
        await _computeWindows(now, reminderMin, libMin, hwHours, hwMode);

    if (channel == null) {
      // 双双关闭：清原生闹钟 + 撤掉窗口期附近可能残留的卡
      try {
        await _alarmChannel.invokeMethod('cancelAll');
      } catch (_) {}
      for (final w in windows) {
        if (w.windowStart.isBefore(now.add(const Duration(hours: 1))) &&
            w.start.isAfter(now.subtract(const Duration(hours: 3)))) {
          try {
            await _courseLiveService.cancel(w.id);
          } catch (_) {}
          try {
            await _flymeLiveService.cancel(w.id);
          } catch (_) {}
        }
      }
      return;
    }

    final events = <Map<String, dynamic>>[];
    for (final w in windows) {
      events.addAll(_eventsFor(w, channel, now));
    }
    try {
      await _alarmChannel.invokeMethod('program', {
        'events': jsonEncode(events),
      });
    } catch (_) {}
    await tick(windowsOverride: windows, nowOverride: now, channelOverride: channel);
  }

  /// 即时对账：窗口内发卡/更新，到点撤卡。tick 驱动 + resume + sync 后各调一次。
  Future<void> tick({
    List<LiveWindow>? windowsOverride,
    DateTime? nowOverride,
    String? channelOverride,
  }) async {
    if (kIsWeb) return;
    if (!AppPlatform.isAndroid) return;
    try {
      final now = nowOverride ?? DateTime.now();
      String? channel = channelOverride;
      int reminderMin = 0;
      int libMin = 0;
      double hwHours = 0;
      String hwMode = 'follow_course';
      if (channel == null || windowsOverride == null) {
        final prefs = await SharedPreferences.getInstance();
        channel ??= _channelOf(prefs);
        reminderMin = prefs.getInt(_kReminder) ?? 0;
        libMin = prefs.getInt(_kLibReminder) ?? 0;
        hwHours = prefs.getDouble(_kHwReminder) ?? 0;
        hwMode = _resolveHwMode(prefs);
      }
      if (channel == null) return;
      final windows = windowsOverride ??
          await _computeWindows(now, reminderMin, libMin, hwHours, hwMode);
      for (final w in windows) {
        if (!w.windowStart.isAfter(now) && now.isBefore(w.start)) {
          await _fireNow(w, channel, now);
        } else if (!now.isBefore(w.start) &&
            now.isBefore(w.start.add(const Duration(hours: 3)))) {
          // 错过撤卡闹钟的兜底：开课 3h 内看到残留就撤
          try {
            await _courseLiveService.cancel(w.id);
          } catch (_) {}
          try {
            await _flymeLiveService.cancel(w.id);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // ---------------- 内部 ----------------

  String? _channelOf(SharedPreferences prefs) {
    final flymeOn = prefs.getBool(_kFlymeLive) ?? false;
    final courseOn = prefs.getBool(_kCourseLive) ?? false;
    if (flymeOn) return 'flyme';
    if (courseOn) return 'aosp';
    return null;
  }

  /// 计算未来 7 天 + 过去 3h（供撤残留）内的窗口。
  Future<List<LiveWindow>> _computeWindows(
    DateTime now,
    int reminderMin,
    int libMin,
    double hwHours,
    String hwMode,
  ) async {
    final collector = windowCollector;
    if (collector == null) return [];
    return collector(now, reminderMin, libMin, hwHours, hwMode);
  }

  /// 单个窗口的原生闹钟事件：发卡 + 数个更新点 + 到点撤卡（更新点至多 6 个）。
  List<Map<String, dynamic>> _eventsFor(
    LiveWindow w,
    String channel,
    DateTime now,
  ) {
    final events = <Map<String, dynamic>>[];
    final startMs = w.start.millisecondsSinceEpoch;
    Map<String, dynamic> ev(int slot, String action, DateTime at) => {
          'code': w.id * 10 + slot,
          'action': action,
          'triggerAt': at.millisecondsSinceEpoch,
          'liveId': w.id,
          'kind': w.kind,
          'name': w.name,
          'location': w.location,
          'startTs': startMs,
          'leadMin': w.leadMin,
          'channel': channel,
          'windowEnd': startMs,
        };
    const fire = 'su.soilzhu.chilleast.LIVE_FIRE';
    const end = 'su.soilzhu.chilleast.LIVE_END';

    if (w.windowStart.isAfter(now)) {
      events.add(ev(0, fire, w.windowStart));
    }
    if (w.leadMin > 1) {
      final step = ((w.leadMin - 1) / 6).ceil().clamp(1, w.leadMin);
      var updates = 0;
      var r = w.leadMin - step;
      final marks = <int>[];
      while (r > 1 && updates < 5) {
        marks.add(r);
        updates++;
        r -= step;
      }
      if (updates < 6) marks.add(1);
      var slot = 1;
      for (final m in marks) {
        final at = w.start.subtract(Duration(minutes: m));
        if (at.isAfter(now)) events.add(ev(slot, fire, at));
        slot++;
      }
    }
    if (w.start.isAfter(now)) {
      events.add(ev(9, end, w.start));
    }
    return events;
  }

  Future<void> _fireNow(LiveWindow w, String channel, DateTime now) async {
    final remaining =
        ((w.start.millisecondsSinceEpoch - now.millisecondsSinceEpoch + 59999) ~/
                60000)
            .clamp(1, w.leadMin);
    final hh = w.start.hour.toString().padLeft(2, '0');
    final mm = w.start.minute.toString().padLeft(2, '0');
    final l10n = await _getL10n();

    final title = w.location.isNotEmpty ? '${w.name} · ${w.location}' : w.name;
    final capsule = w.location.isNotEmpty ? w.location : w.name;

    if (w.kind == 'library') {
      final text = l10n.liveMinutesRemainingSeat(remaining);
      if (channel == 'flyme') {
        await _flymeLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          capsuleText: capsule,
          timeText: l10n.liveSeatStartingTime('$hh:$mm'),
          whenMs: w.start.millisecondsSinceEpoch,
        );
      } else {
        await _courseLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          shortText: capsule,
          progress: w.leadMin - remaining,
          total: w.leadMin,
          whenMs: w.start.millisecondsSinceEpoch,
        );
      }
    } else if (w.kind == 'exam') {
      final text = l10n.liveMinutesRemainingExam(remaining);
      if (channel == 'flyme') {
        await _flymeLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          capsuleText: capsule,
          timeText: l10n.liveExamStartingTime('$hh:$mm'),
          whenMs: w.start.millisecondsSinceEpoch,
        );
      } else {
        await _courseLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          shortText: capsule,
          progress: w.leadMin - remaining,
          total: w.leadMin,
          whenMs: w.start.millisecondsSinceEpoch,
        );
      }
    } else if (w.kind == 'homework') {
      final String timeLabel;
      if (remaining < 60) {
        timeLabel = l10n.minutesCount(remaining);
      } else {
        final h = remaining ~/ 60;
        final m = remaining % 60;
        timeLabel = m == 0
            ? l10n.hoursCount('$h')
            : '${l10n.hoursCount('$h')}${l10n.minutesCount(m)}';
      }
      final text = l10n.homeworkDueIn(timeLabel);
      if (channel == 'flyme') {
        await _flymeLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          capsuleText: capsule,
          timeText: l10n.liveHomeworkDueTime('$hh:$mm'),
          whenMs: w.start.millisecondsSinceEpoch,
        );
      } else {
        await _courseLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          shortText: capsule,
          progress: w.leadMin - remaining,
          total: w.leadMin,
          whenMs: w.start.millisecondsSinceEpoch,
        );
      }
    } else {
      final text = l10n.liveMinutesRemainingClass(remaining);
      if (channel == 'flyme') {
        await _flymeLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          capsuleText: capsule,
          timeText: l10n.liveClassStartingTime('$hh:$mm'),
          whenMs: w.start.millisecondsSinceEpoch,
        );
      } else {
        await _courseLiveService.upsert(
          id: w.id,
          title: title,
          text: text,
          shortText: capsule,
          progress: w.leadMin - remaining,
          total: w.leadMin,
          whenMs: w.start.millisecondsSinceEpoch,
        );
      }
    }
  }
}

class _ResumeObserver extends WidgetsBindingObserver {
  final Future<void> Function() onResume;
  _ResumeObserver(this.onResume);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(onResume().catchError((_) {}));
    }
  }
}
