import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/adapters/host_ports_adapters.dart';
import '../../core/contracts/settings_contracts.dart';
import '../../core/contracts/xgxt_session_contract.dart';
import '../../core/network/dio_client.dart';
import '../../features/cloudisk/providers/cloud_sync_prompt_controller.dart';
import '../../features/cloudisk/services/cloud_backup_contracts.dart';
import '../../features/exam/providers/exam_provider.dart';
import '../../features/exam/services/exam_storage.dart';
import '../../features/home/providers/home_hooks.dart';
import '../../features/home/providers/home_semester_report_banner_provider.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/homework/providers/homework_provider.dart';
import '../../features/leave/services/leave_service.dart';
import '../../features/library/providers/library_provider.dart';
import '../../features/profile/models/appearance_state.dart';
import '../../features/profile/providers/appearance_provider.dart';
import '../../features/profile/providers/profile_hooks.dart';
import '../../features/profile/providers/settings_provider.dart';
import '../../features/profile/services/backup_provider_refresh.dart';
import '../../features/questionnaire/services/questionnaire_service.dart';
import '../../features/semester_report/providers/semester_report_provider.dart';
import '../../features/teaching_eval/providers/teaching_eval_provider.dart';
import '../../features/timetable/models/timetable_agenda_item.dart';
import '../../features/timetable/providers/timetable_settings_provider.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/timetable/utils/date_calculator.dart';
import '../../features/workspace/providers/workspace_functions_provider.dart';
import '../router/app_route_registry.dart';
import 'profile_overrides.dart';

/// Feature-to-feature hook overrides (cloudisk, exam, homework, library,
/// timetable, leave, questionnaire, workspace).
List<Override> buildFeatureHookOverrides() {
  return [
    // Cloudisk hooks
    cloudReloginCallbackProvider.overrideWith(
      (ref) => (username, password) async {
        await ref.read(campusSessionManagerProvider).loginWithCredentials(
              username,
              password,
              saveCredentials: false,
            );
        return const <Uri, List<dynamic>>{};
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
      (ref) => () =>
          ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    homeworkRescheduleNotificationsProvider.overrideWith(
      (ref) => () =>
          ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    libraryRescheduleNotificationsProvider.overrideWith(
      (ref) => () =>
          ref.read(notificationReschedulerProvider).rescheduleNotifications(),
    ),
    timetableRescheduleNotificationsProvider.overrideWith(
      (ref) => () =>
          ref.read(notificationReschedulerProvider).rescheduleNotifications(),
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
            isExpired: ExamStorage.isExamExpired(exam, now),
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
    teachingEvalGatewayProvider.overrideWith(
      (ref) => TeachingEvalGatewayImpl(dio: ref.watch(dioClientProvider).dio),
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
                svgAsset: item.svgAsset,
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
    currentAcademicWeekProvider.overrideWith(
      (ref) => () async {
        final firstWeekMonday =
            await TimetableStorage().resolveFirstWeekMonday();
        return DateCalculator.getCurrentWeekNumber(
          firstWeekMonday,
          DateTime.now(),
        );
      },
    ),
    semesterReportLocalTimetableProvider.overrideWith(
      (ref) => () async {
        final storage = TimetableStorage();
        final courses = await storage.readCourseList();
        final firstWeekMonday = await storage.resolveFirstWeekMonday();
        return (courses: courses, firstWeekMonday: firstWeekMonday);
      },
    ),
    homeSemesterStatusProvider.overrideWith((ref) async {
      ref.watch(homeTimetableStatusTickProvider);
      final firstWeekMonday =
          await TimetableStorage().resolveFirstWeekMonday();
      final currentWeek = DateCalculator.getCurrentWeekNumber(
        firstWeekMonday,
        DateTime.now(),
      );
      return (
        currentWeek: currentWeek,
        semesterKey: formatHomeSemesterKey(firstWeekMonday),
      );
    }),
    semesterReportMarkViewedProvider.overrideWith(
      (ref) => () async {
        final status = await ref.read(homeSemesterStatusProvider.future);
        final key = status.semesterKey;
        if (key != null) {
          await ref
              .read(homeSemesterReportViewedProvider.notifier)
              .markViewed(key);
        }
      },
    ),
  ];
}
