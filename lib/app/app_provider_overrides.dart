import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/contracts/agenda_contracts.dart';
import '../core/contracts/backup_contracts.dart';
import '../core/contracts/settings_contracts.dart';
import '../core/contracts/xgxt_session_contract.dart';
import '../core/network/cookie_manager.dart';
import '../core/network/dio_client.dart';
import '../core/state/auth_state.dart';
import 'bootstrap/startup_tasks.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/services/http_login_service.dart';
import '../features/cloudisk/providers/cloud_sync_prompt_controller.dart';
import '../features/cloudisk/services/cloud_backup_contracts.dart';
import '../features/cloudisk/services/cloud_backup_manager.dart';
import '../features/exam/providers/exam_provider.dart';
import '../features/exam/services/exam_notification_scheduler.dart';
import '../features/exam/services/exam_storage.dart';
import '../features/home/models/home_feed_models.dart';
import '../features/home/providers/home_hooks.dart';
import '../features/homework/models/homework_model.dart';
import '../features/homework/providers/homework_provider.dart';
import '../features/homework/screens/homework_screen.dart';
import '../features/homework/services/homework_notification_scheduler.dart';
import '../features/homework/services/homework_storage.dart';
import '../features/leave/models/leave_models.dart';
import '../features/leave/providers/leave_cache_provider.dart';
import '../features/leave/screens/leave_detail_screen.dart';
import '../features/leave/services/leave_service.dart';
import '../features/library/models/library_models.dart';
import '../features/library/providers/library_provider.dart';
import '../features/library/services/library_notification_scheduler.dart';
import '../features/library/services/library_storage.dart';
import '../features/notice/screens/notice_list_screen.dart';
import '../features/profile/models/appearance_state.dart';
import '../features/profile/providers/appearance_provider.dart';
import '../features/profile/providers/profile_hooks.dart';
import '../features/profile/providers/settings_provider.dart';
import '../features/profile/services/backup_export_service.dart';
import '../features/profile/services/backup_provider_refresh.dart';
import '../features/questionnaire/models/questionnaire_models.dart';
import '../features/questionnaire/providers/questionnaire_cache_provider.dart';
import '../features/questionnaire/screens/questionnaire_detail_screen.dart';
import '../features/questionnaire/services/questionnaire_service.dart';
import '../features/repairs/models/repair_models.dart';
import '../features/repairs/providers/repair_cache_provider.dart';
import '../features/repairs/screens/repair_detail_screen.dart';
import '../features/timetable/models/course_model.dart';
import '../features/timetable/models/timetable_agenda_item.dart';
import '../features/timetable/providers/timetable_settings_provider.dart';
import '../features/timetable/providers/timetable_status_provider.dart';
import '../features/timetable/screens/timetable_screen.dart';
import '../features/timetable/services/course_notification_scheduler.dart';
import '../features/timetable/services/course_reminder_storage.dart';
import '../features/timetable/services/timetable_service.dart';
import '../features/timetable/services/timetable_storage.dart';
import '../features/timetable/services/timetable_subscription_service.dart';
import '../features/timetable/utils/course_color_utils.dart';
import '../features/timetable/utils/date_calculator.dart';
import '../features/timetable/utils/ics_parser.dart';
import '../features/timetable/utils/week_parser.dart';
import '../features/workspace/providers/campus_card_cache_provider.dart';
import '../features/workspace/providers/electricity_cache_provider.dart';
import '../features/workspace/providers/workspace_functions_provider.dart';
import '../features/workspace/screens/functions_screen.dart';
import '../features/workspace/screens/webview_detail_screen.dart';
import '../features/workspace/services/campus_card_service.dart';
import '../features/xgxt/services/xgxt_login_service.dart';
import 'router/app_route_registry.dart';

class _AppNotificationRescheduler implements NotificationRescheduler {
  final Ref _ref;
  const _AppNotificationRescheduler(this._ref);

  @override
  Future<void> rescheduleNotifications() =>
      _ref.read(settingsProvider.notifier).rescheduleNotifications();
}

class _AppTimetableSettingsContract implements TimetableSettingsContract {
  final Ref _ref;
  const _AppTimetableSettingsContract(this._ref);

  @override
  int get courseReminderMinutes => _ref.watch(settingsProvider).reminderMinutes;

  @override
  Future<void> setReminderMinutes(int minutes) =>
      _ref.read(settingsProvider.notifier).setReminderMinutes(minutes);

  @override
  Future<void> setManualFirstWeekMonday(DateTime monday) =>
      _ref.read(settingsProvider.notifier).setManualFirstWeekMonday(monday);
}

class _AppXgxtSessionContract implements XgxtSessionContract {
  final Ref _ref;
  const _AppXgxtSessionContract(this._ref);

  @override
  Future<void> performXgxtCasLogin() => XgxtLoginService(
        dioClient: _ref.read(dioClientProvider),
        cookieManager: _ref.read(appCookieManagerProvider),
      ).performXgxtCasLogin();
}

/// App-layer [CloudBackupSerializer] backed by [BackupExportService].
class AppCloudBackupSerializer implements CloudBackupSerializer {
  const AppCloudBackupSerializer();

  @override
  String get modernBackupFormat => BackupExportService.modernBackupFormat;

  @override
  String get legacyBackupFormat => BackupExportService.legacyBackupFormat;

  @override
  Future<void> clearUnknownFields() => BackupExportService.clearUnknownFields();

  @override
  Map<String, dynamic> parseBackupJson(String jsonStr) =>
      BackupExportService.parseBackupJson(jsonStr);

  @override
  Future<void> applyBackupData(Map<String, dynamic> backup) =>
      BackupExportService.applyBackupData(backup);

  @override
  Future<Map<String, dynamic>> buildBackupData({required String format}) =>
      BackupExportService.buildBackupData(format: format);
}

/// App-layer [CloudBackupHook] backed by [CloudBackupManager.instance].
class AppCloudBackupHook implements CloudBackupHook {
  const AppCloudBackupHook();

  @override
  void markDirty() => CloudBackupManager.instance.markDirty();

  @override
  Future<bool> initialSync() async {
    final result = await CloudBackupManager.instance.initialSync();
    return result.outcome != InitialSyncOutcome.failed;
  }

  @override
  Future<void> syncNow() async {
    await CloudBackupManager.instance.initialSync();
  }
}

Future<void> appCloudSessionRelogin(String username, String password) async {
  await HttpLoginService().login(username, password);
}

/// Builds all root [ProviderScope] overrides connecting decoupled core contracts
/// and feature hooks across `lib/features/*`.
List<Override> buildAppProviderOverrides() {
  return [
    // Network singletons initialized during AppBootstrap
    appCookieManagerProvider.overrideWithValue(startupCookieManager),
    dioClientProvider.overrideWithValue(startupDioClient),

    // Core contracts
    notificationReschedulerProvider.overrideWith(
      (ref) => _AppNotificationRescheduler(ref),
    ),
    timetableSettingsContractProvider.overrideWith(
      (ref) => _AppTimetableSettingsContract(ref),
    ),
    xgxtSessionContractProvider.overrideWith(
      (ref) => _AppXgxtSessionContract(ref),
    ),
    agendaExamsProvider.overrideWith((ref) {
      return ref.watch(examProvider).whenData(
            (exams) => exams
                .map(
                  (e) => AgendaExamItem(
                    id: e.id,
                    courseName: e.courseName.isNotEmpty ? e.courseName : e.title,
                    startTime: e.startTime,
                    endTime: e.endTime,
                    timeDisplay: e.rawTimeStrs.isNotEmpty
                        ? e.rawTimeStrs.first
                        : '',
                    location: e.location ?? '',
                    status: e.status,
                    isManual: e.isManual,
                    isFinished: e.endTime != null &&
                        e.endTime!.isBefore(DateTime.now()),
                  ),
                )
                .toList(),
          );
    }),
    agendaHomeworksProvider.overrideWith((ref) {
      return ref.watch(homeworkProvider).whenData(
            (homeworks) => homeworks
                .map(
                  (h) => AgendaHomeworkItem(
                    id: h.id,
                    title: h.title,
                    courseName: h.courseName,
                    dueDate: h.endTime,
                    isCompleted: h.status != HomeworkStatus.pending,
                  ),
                )
                .toList(),
          );
    }),

    // Profile hooks
    profileCloudBackupMarkDirtyProvider.overrideWith(
      (ref) => () => ref.read(backupDirtyNotifierProvider).markDirty(),
    ),
    profileCloudBackupInitialSyncProvider.overrideWith((ref) {
      return () async {
        final result = await ref.read(cloudBackupManagerProvider).initialSync();
        return CloudSyncResult(
          switch (result.outcome) {
            InitialSyncOutcome.pulled => CloudSyncOutcome.pulled,
            InitialSyncOutcome.pushed => CloudSyncOutcome.pushed,
            InitialSyncOutcome.failed => CloudSyncOutcome.failed,
          },
          result.backup,
        );
      };
    }),
    profileTimetableStorageHookProvider.overrideWith((ref) {
      final storage = TimetableStorage();
      return ProfileTimetableStorageHook(
        readManualFirstWeekMonday: storage.readManualFirstWeekMonday,
        saveManualFirstWeekMonday: storage.saveManualFirstWeekMonday,
        resolveFirstWeekMonday: storage.resolveFirstWeekMonday,
        clearTimetableOnAutoSyncDisabled: () async {
          await storage.deleteTimetable();
          await storage.deleteMetadata();
          await storage.deleteCourseList();
          await storage.deleteRawCourseList();
        },
        downloadAndSaveTimetable: ({required String semester}) =>
            ref.read(timetableServiceProvider).downloadAndSaveTimetable(
          semester: semester,
          firstWeekMonday: null,
        ),
      );
    }),
    profileTimetableSubscriptionHookProvider.overrideWith((ref) {
      final service = TimetableSubscriptionService();
      return ProfileTimetableSubscriptionHook(
        setEnabled: service.setEnabled,
        getUuid: service.getUuid,
        resetUuid: service.resetUuid,
        buildSubscriptionUrl: TimetableSubscriptionService.buildSubscriptionUrl,
      );
    }),
    profileNotificationRescheduleHooksProvider.overrideWith((ref) {
      final reminderStorage = ref.read(courseReminderStorageProvider);
      return [
        // 1. 课程提醒
        (notificationService, settings) async {
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          if (liveOn) return;
          final storage = TimetableStorage();
          if (!await storage.hasLocalTimetable()) return;
          final List<CourseModel> courses = await storage.readCourseList();
          if (courses.isEmpty) return;
          final firstWeekMonday = await storage.resolveFirstWeekMonday();
          await notificationService.scheduleCourseReminders(
            courses,
            firstWeekMonday,
            settings.reminderMinutes,
            reminderStorage: reminderStorage,
          );
        },
        // 2. 考试提醒
        (notificationService, settings) async {
          if (settings.reminderMinutes <= 0) return;
          final exams = await ExamStorage().readExamList();
          if (exams.isEmpty) return;
          await notificationService.scheduleExamReminders(
            exams,
            settings.reminderMinutes,
          );
        },
        // 3. 作业提醒
        (notificationService, settings) async {
          final homeworks = await HomeworkStorage().readHomeworkList();
          if (homeworks.isEmpty) return;
          await notificationService.scheduleHomeworkReminders(
            homeworks,
            settings.homeworkReminderHours,
            repeatEnabled: settings.homeworkRepeatEnabled,
            repeatIntervalMinutes: settings.homeworkRepeatIntervalMinutes,
            remindAfterDue: settings.homeworkRemindAfterDue,
          );
        },
        // 4. 图书馆预约提醒
        (notificationService, settings) async {
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          if (liveOn) return;
          final reserves = await LibraryStorage.getCachedReserves();
          if (reserves.isEmpty) return;
          await notificationService.scheduleLibraryReminders(
            reserves,
            settings.libraryReminderMinutes,
          );
        },
      ];
    }),
    profileBackupExtraRefreshHooksProvider.overrideWith((ref) {
      return [
        (r, _) => r.read(homeworkProvider.notifier).reloadFromStorage(),
        (_, __) => CourseColorUtils.reload(),
        (r, _) => r.read(examProvider.notifier).reloadFromStorage(),
        (r, _) => r.read(electricityCacheProvider.notifier).refresh(),
        (r, _) => r.read(campusCardCacheProvider.notifier).refresh(),
        (r, _) => r.read(timetableStatusProvider.notifier).refresh(),
      ];
    }),
    profileLoginSheetBuilderProvider.overrideWith(
      (ref) => (_) => const LoginScreen(),
    ),

    // Cloudisk hooks
    cloudReloginCallbackProvider.overrideWith(
      (ref) => (username, password) async {
        final result = await HttpLoginService().login(username, password);
        return result.cookies;
      },
    ),
    cloudBackupSerializerProvider.overrideWith(
      (ref) => const AppCloudBackupSerializer(),
    ),
    cloudSyncSettingsHookProvider.overrideWith((ref) {
      final settings = ref.read(settingsProvider);
      final notifier = ref.read(settingsProvider.notifier);
      return CloudSyncSettingsHook(
        readInitialSettings: () => CloudSyncInitialSettings(
          reminderMinutes: settings.reminderMinutes,
          homeworkReminderHours: settings.homeworkReminderHours,
          libraryReminderMinutes: settings.libraryReminderMinutes,
          courseLiveEnabled: settings.courseLiveEnabled,
          flymeLiveEnabled: settings.flymeLiveEnabled,
        ),
        enableCloudBackupAutoSync: () async {
          final result = await notifier.setCloudBackupAutoSyncEnabled(true);
          if (result == null) return null;
          return (
            pulled: result.outcome == CloudSyncOutcome.pulled,
            backup: result.backup,
          );
        },
        enableTimetableAutoSync: () => notifier.setTimetableAutoSyncEnabled(true),
        setCourseReminderMinutes: notifier.setReminderMinutes,
        setCourseLiveEnabled: notifier.setCourseLiveEnabled,
        setFlymeLiveEnabled: notifier.setFlymeLiveEnabled,
        setHomeworkReminderHours: notifier.setHomeworkReminderHours,
        setLibraryReminderMinutes: notifier.setLibraryReminderMinutes,
        enableTimetableSubscription: () =>
            notifier.setTimetableSubscriptionEnabled(true),
        refreshAfterRestore: (r, backup) =>
            BackupProviderRefresh.refreshAfterRestore(r, backup),
      );
    }),

    // Feature notification reschedule & session hooks
    examRescheduleNotificationsProvider.overrideWith(
      (ref) => () => ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    homeworkRescheduleNotificationsProvider.overrideWith(
      (ref) => () => ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    libraryRescheduleNotificationsProvider.overrideWith(
      (ref) => () => ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    timetableRescheduleNotificationsProvider.overrideWith(
      (ref) => () => ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    timetableExternalAgendaItemsProvider.overrideWith((ref) {
      final now = DateTime.now();
      final exams = ref.watch(examProvider).valueOrNull ?? const [];
      final homeworks = ref.watch(homeworkProvider).valueOrNull ?? const [];
      final firstWeekMondayIso =
          ref.watch(timetableDisplaySettingsProvider).manualFirstWeekMondayIso;
      final firstWeekMonday = firstWeekMondayIso != null
          ? DateTime.tryParse(firstWeekMondayIso)
          : null;

      return <TimetableAgendaItem>[
        for (final exam in exams)
          TimetableAgendaItem(
            kind: TimetableAgendaItemKind.exam,
            id: exam.id,
            title: exam.title,
            courseName: exam.courseName,
            time: exam.time,
            location: exam.location,
            status: exam.status,
            detailUrl: exam.detailUrl,
            isCurrentSemester: exam.isCurrentSemester(
              firstWeekMonday: firstWeekMonday,
              referenceTime: now,
            ),
            isExpired: exam.time != null && exam.time!.isBefore(now),
          ),
        for (final hw in homeworks)
          TimetableAgendaItem(
            kind: TimetableAgendaItemKind.homework,
            id: hw.id,
            title: hw.title,
            courseName: hw.courseName,
            time: hw.endTime,
            detailUrl: hw.dataUrl,
            isPending: hw.status == HomeworkStatus.pending,
          ),
      ];
    }),
    timetablePostRefreshHookProvider.overrideWith(
      (ref) => () => ref.read(examProvider.notifier).refresh(),
    ),
    leaveXgxtReloginProvider.overrideWith(
      (ref) => () => ref.read(xgxtSessionContractProvider).performXgxtCasLogin(),
    ),
    questionnaireXgxtReloginProvider.overrideWith(
      (ref) => () => ref.read(xgxtSessionContractProvider).performXgxtCasLogin(),
    ),

    // Workspace functions hooks
    workspaceFunctionsConfigProvider.overrideWith((ref) {
      final appearance = ref.watch(appearanceProvider);
      return WorkspaceFunctionsConfig(
        functionItems: appearance.functionItems
            .map(
              (item) => WorkspaceFunctionItem(
                id: item.id,
                label: item.label,
                icon: item.icon,
                color: item.color,
                isVisible: item.isVisible,
                titleBuilder: (ctx) => item.getLocalizedTitle(ctx),
              ),
            )
            .toList(),
        functionGroupOrder: appearance.functionGroupOrder,
        hiddenFunctionGroups: appearance.hiddenFunctionGroups,
        groups: functionGroups
            .map(
              (g) => WorkspaceFunctionGroup(
                titleKey: g.titleKey,
                ids: g.ids,
              ),
            )
            .toList(),
        groupTitleBuilder: functionGroupTitle,
      );
    }),
    functionEmbeddedBuilderProvider.overrideWith(
      (ref) => (routeId, extra) =>
          AppRouteRegistry.createScreenWidget(routeId, extra),
    ),

    // Home hooks
    homeEmbeddedBuilderProvider.overrideWith(
      (ref) => (routePath, extra) {
        final id = routePath.startsWith('/') ? routePath.substring(1) : routePath;
        if (id == 'repair_detail' && extra is RepairOrder) {
          return RepairDetailScreen(order: extra);
        }
        if (id == 'leave_detail' && extra is LeaveRecord) {
          return LeaveDetailScreen(item: extra);
        }
        if (id == 'questionnaire_detail' && extra is QuestionnaireItem) {
          return QuestionnaireDetailScreen(item: extra);
        }
        if (id == 'webview' && extra is Map<String, dynamic>) {
          return WebViewDetailScreen(
            title: extra['title'] as String,
            url: extra['url'] as String,
            homeUrl: extra['homeUrl'] as String?,
            userAgent: extra['userAgent'] as String?,
            showAppBar: (extra['showAppBar'] as bool?) ?? true,
            showWebBack: (extra['showWebBack'] as bool?) ?? false,
            appBarColor: extra['appBarColor'] as Color?,
            allowExternalLinks: (extra['allowExternalLinks'] as bool?) ?? false,
          );
        }
        return AppRouteRegistry.createScreenWidget(
          id,
          extra is Map<String, dynamic> ? extra : null,
        );
      },
    ),
    homeTabWidgetsProvider.overrideWithValue(
      const [
        TimetableScreen(),
        HomeworkScreen(),
        NoticeListScreen(),
        FunctionsScreen(),
      ],
    ),
    homeSyncCloudBackupProvider.overrideWith(
      (ref) => () => ref.read(cloudBackupManagerProvider).syncNow(),
    ),
    homeGetLastSeenGuideVersionProvider.overrideWith(
      (ref) => (key) =>
          ref.read(cloudBackupManagerProvider).getLastSeenGuideVersion(key),
    ),
    homeCloudSyncPromptPendingProvider.overrideWith(
      (ref) => ref.watch(cloudSyncPromptPendingProvider),
    ),
    homePrewarmPaymentCodeProvider.overrideWith(
      (ref) => () => ref.read(campusCardServiceProvider).fetchPaymentCode(),
    ),
    homeCampusCardUrlProvider.overrideWith(
      (ref) => () => ref.read(campusCardServiceProvider).getCampusCardHomeUrl(),
    ),
    homeRefreshDetailCachesProvider.overrideWith(
      (ref) => () {
        ref.read(campusCardCacheProvider.notifier).refresh();
        ref.read(electricityCacheProvider.notifier).refresh();
        ref.read(leaveCacheProvider.notifier).refresh();
        ref.read(repairCacheProvider.notifier).refresh();
        ref.read(questionnaireCacheProvider.notifier).refresh();
      },
    ),
    homeTimetableStatusTickProvider.overrideWith(
      (ref) => ref.watch(timetableStatusProvider) ? 1 : 0,
    ),
    homeRefreshAllFeedsProvider.overrideWith(
      (ref) => () async {
        final auth = ref.read(authStateProvider);
        final futures = <Future<void>>[
          ref.read(examProvider.notifier).refresh(),
          ref.read(cachedLibraryReserveProvider.notifier).refresh(),
          ref.read(leaveCacheProvider.notifier).refresh(),
          ref.read(repairCacheProvider.notifier).refresh(),
          ref.read(questionnaireCacheProvider.notifier).refresh(),
          ref.read(campusCardCacheProvider.notifier).refresh(),
          ref.read(electricityCacheProvider.notifier).refresh(),
          ref.read(timetableStatusProvider.notifier).refresh(),
        ];
        if (auth.username != null) {
          futures.add(ref.read(homeworkProvider.notifier).refresh(auth.username!));
        }
        await Future.wait(futures);
      },
    ),
    homeAppearanceConfigProvider.overrideWith((ref) {
      final appearance = ref.watch(appearanceProvider);
      return HomeAppearanceConfig(
        feedOrder: appearance.feedItems
            .where((item) => item.isVisible)
            .map((item) => item.id)
            .toList(),
        feedAutoSort: appearance.feedAutoSort,
        homeItems: appearance.homeItems
            .map(
              (item) => HomeQuickActionItem(
                id: item.id,
                label: item.label,
                icon: item.icon,
                color: item.color,
                isVisible: item.isVisible,
                titleBuilder: (ctx) => item.getLocalizedTitle(ctx),
              ),
            )
            .toList(),
      );
    }),
    homeTimetablePreviewLoaderProvider.overrideWith((ref) {
      return () async {
        final storage = TimetableStorage();
        if (!await storage.hasLocalTimetable()) {
          return const HomeTimetablePreviewData();
        }
        final icsContent = await storage.readTimetable();
        if (icsContent == null) {
          return const HomeTimetablePreviewData();
        }
        final allCourses = IcsParser.parse(icsContent);
        final current = DateTime.now();
        final isAfter10PM = current.hour >= 22;
        final targetDate =
            isAfter10PM ? current.add(const Duration(days: 1)) : current;
        final dayOfWeek = targetDate.weekday;
        final firstWeekMonday = await storage.resolveFirstWeekMonday();
        final targetWeek =
            DateCalculator.getCurrentWeekNumber(firstWeekMonday, targetDate);

        final previewCourses = allCourses.where((course) {
          if (course.dayOfWeek != dayOfWeek) return false;
          if (targetWeek > 0) {
            return WeekParser.parseWeeks(course.weeks).contains(targetWeek);
          }
          return true;
        }).toList();

        final upcoming = <CourseModel>[];
        if (!isAfter10PM) {
          final currentMinutes = current.hour * 60 + current.minute;
          for (final course in previewCourses) {
            final end = DateCalculator.getSectionTime(course.endPeriod)['end'];
            if (end != null && end.hour * 60 + end.minute > currentMinutes) {
              upcoming.add(course);
            }
          }
        } else {
          upcoming.addAll(previewCourses);
        }
        upcoming.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));

        return HomeTimetablePreviewData(
          courses: upcoming.map((c) {
            final start = DateCalculator.getSectionTime(c.startPeriod)['start'];
            final end = DateCalculator.getSectionTime(c.endPeriod)['end'];
            String fmt(TimeOfDay? t) => t == null
                ? ''
                : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
            return HomeCourseItem(
              name: c.name,
              classroom: c.classroom,
              teacher: c.teacher,
              weeks: c.weeks,
              dayOfWeek: c.dayOfWeek,
              startPeriod: c.startPeriod,
              endPeriod: c.endPeriod,
              startTimeText: fmt(start),
              endTimeText: fmt(end),
              color: CourseColorUtils.getColorForCourse(c.name),
            );
          }).toList(),
          isShowingTomorrow: isAfter10PM,
          previewDate:
              DateTime(targetDate.year, targetDate.month, targetDate.day),
        );
      };
    }),
    homeExamsProvider.overrideWith((ref) {
      final now = DateTime.now();
      final firstWeekMondayIso =
          ref.watch(timetableDisplaySettingsProvider).manualFirstWeekMondayIso;
      final firstWeekMonday = firstWeekMondayIso != null
          ? DateTime.tryParse(firstWeekMondayIso)
          : null;
      return ref.watch(examProvider).whenData(
            (exams) => exams
                .map(
                  (e) => HomeExamItem(
                    title: e.title,
                    courseName: e.courseName,
                    time: e.time,
                    location: e.location,
                    status: e.status,
                    detailUrl: e.detailUrl,
                    isCurrentSemester: e.isCurrentSemester(
                      firstWeekMonday: firstWeekMonday,
                      referenceTime: now,
                    ),
                    isExpired: e.time != null && e.time!.isBefore(now),
                  ),
                )
                .toList(),
          );
    }),
    homeHomeworksProvider.overrideWith((ref) {
      return ref.watch(homeworkProvider).whenData(
            (homeworks) => homeworks
                .map(
                  (h) => HomeHomeworkItem(
                    id: h.id,
                    title: h.title,
                    courseName: h.courseName,
                    endTime: h.endTime,
                    isPending: h.status == HomeworkStatus.pending,
                    isManual: h.isManual,
                    detailUrl: h.dataUrl,
                  ),
                )
                .toList(),
          );
    }),
    homeLibraryReservesProvider.overrideWith((ref) {
      return ref.watch(cachedLibraryReserveProvider).whenData(
            (reserves) => reserves
                .map(
                  (r) => HomeLibraryReserveItem(
                    id: r.id,
                    seatNum: r.seatNum,
                    fullRoomName: r.fullRoomName,
                    thirdLevelName: r.thirdLevelName,
                    today:
                        '${r.startTime.year}-${r.startTime.month.toString().padLeft(2, '0')}-${r.startTime.day.toString().padLeft(2, '0')}',
                    startTime: r.startTime,
                    endTime: r.endTime,
                    isCancelledOrCompleted:
                        r.reserveStatus == ReserveStatus.cancelled ||
                            r.reserveStatus == ReserveStatus.completed,
                    canSignBack: r.reserveStatus.canSignBack,
                    rawPayload: r,
                  ),
                )
                .toList(),
          );
    }),
    homeLeavesProvider.overrideWith((ref) {
      return ref.watch(leaveCacheProvider).whenData(
            (leaves) => leaves
                .map(
                  (l) => HomeLeaveItem(
                    id: l.id,
                    typeName: l.typeName,
                    timeRange: l.timeRange,
                    startTime: l.startTime,
                    endTime: l.endTime,
                    auditStatus: l.auditStatus,
                    auditStatusName: l.auditStatusName,
                    auditResultName: l.auditResultName,
                    isApproved: l.auditStatus == '2',
                    isRejected: l.auditStatus == '3',
                    rawPayload: l,
                  ),
                )
                .toList(),
          );
    }),
    homeRepairsProvider.overrideWith((ref) {
      return ref.watch(repairCacheProvider).whenData(
            (repairs) => repairs
                .map(
                  (r) => HomeRepairItem(
                    id: r.id,
                    title: r.title,
                    statusName: r.status,
                    address: r.department,
                    submitTime: r.createdAt?.toIso8601String() ?? '',
                    createdAt: r.createdAt,
                    rawPayload: r,
                  ),
                )
                .toList(),
          );
    }),
    homeQuestionnairesProvider.overrideWith((ref) {
      return ref.watch(questionnaireCacheProvider).whenData(
            (items) => items
                .map(
                  (q) => HomeQuestionnaireItem(
                    id: q.dm,
                    title: q.title,
                    timeRange: q.timeRange,
                    endTime: q.endTime,
                    statusName: q.isSubmitted ? '已提交' : '未提交',
                    isSubmitted: q.isSubmitted,
                    isExpired: q.isExpired,
                    rawPayload: q,
                  ),
                )
                .toList(),
          );
    }),
    homeBalanceProvider.overrideWith((ref) {
      final cardAsync = ref.watch(campusCardCacheProvider);
      final cardInfo = cardAsync.valueOrNull;
      final eleState = ref.watch(electricityCacheProvider);
      final slots = <HomeElectricitySlot>[];
      for (var i = 0; i < eleState.rooms.length; i++) {
        final room = eleState.rooms[i];
        if (room == null) continue;
        final balance = i < eleState.balances.length ? eleState.balances[i] : null;
        slots.add(
          HomeElectricitySlot(
            slot: i,
            areaName: room.areaName,
            buildingName: room.buildingName,
            roomName: room.roomName,
            roomId: room.roomId,
            rawBalance: balance?.balance,
          ),
        );
      }
      final firstBalance = slots.isNotEmpty && slots.first.rawBalance != null
          ? double.tryParse(slots.first.rawBalance!)
          : null;
      return HomeBalanceData(
        cardName: cardInfo?.name,
        cardIdSerial: cardInfo?.idserial,
        cardBalanceText: cardInfo?.balance,
        electricityBalance: firstBalance,
        electricitySlots: slots,
        hasCardInfo: cardInfo != null,
        isCardLoading: cardAsync.isLoading,
        isElectricityLoading: eleState.isLoading,
        hasCardError: cardAsync.hasError,
        hasElectricityError: eleState.error != null,
      );
    }),
    homeLibrarySignInProvider.overrideWith(
      (ref) => (item) async {
        final raw = item.rawPayload;
        if (raw is! LibraryReserveModel) return false;
        return ref.read(cachedLibraryReserveProvider.notifier).signInSeat(raw);
      },
    ),
    homeLibrarySignBackProvider.overrideWith(
      (ref) => (item) async {
        final raw = item.rawPayload;
        if (raw is! LibraryReserveModel) return false;
        return ref.read(cachedLibraryReserveProvider.notifier).signBackSeat(raw);
      },
    ),
    homeLibraryCancelProvider.overrideWith(
      (ref) => (reserveId) => ref
          .read(cachedLibraryReserveProvider.notifier)
          .cancelReservation(reserveId),
    ),
  ];
}
