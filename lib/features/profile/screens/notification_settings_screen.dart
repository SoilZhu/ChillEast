import '../../../core/platform/platform_info.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import '../providers/notification_settings_controller.dart';
import '../providers/settings_provider.dart';
import '../widgets/notification_setting_items.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final courseDurations = [
      (label: l10n.notifDurationNone, value: 0),
      for (final m in [5, 10, 20, 30, 40, 50, 60])
        (label: l10n.notifMinutesBefore(m), value: m),
    ];

    final homeworkDurations = [
      (label: l10n.notifDurationNone, value: 0.0),
      (label: l10n.notifHoursBefore('0.5'), value: 0.5),
      (label: l10n.notifHoursBefore('1'), value: 1.0),
      (label: l10n.notifHoursBefore('2'), value: 2.0),
      (label: l10n.notifHoursBefore('6'), value: 6.0),
      (label: l10n.notifHoursBefore('12'), value: 12.0),
      (label: l10n.notifHoursBefore('24'), value: 24.0),
      (label: l10n.notifHoursBefore('48'), value: 48.0),
    ];

    final homeworkModes = [
      (
        label: l10n.homeworkReminderModeFollowCourse,
        value: HomeworkReminderMode.followCourse,
      ),
      (
        label: l10n.homeworkReminderModeRepeat,
        value: HomeworkReminderMode.repeat,
      ),
      (
        label: l10n.homeworkReminderModeOnce,
        value: HomeworkReminderMode.once,
      ),
    ];

    final homeworkRepeatIntervals = [
      (label: l10n.notifMinutesInterval(15), value: 15),
      (label: l10n.notifMinutesInterval(30), value: 30),
      (label: l10n.notifHoursInterval('1'), value: 60),
      (label: l10n.notifHoursInterval('2'), value: 120),
      (label: l10n.notifHoursInterval('4'), value: 240),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(l10n.notificationSettings),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF202124),
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      body: ListView(
        children: [
          if (AppPlatform.isAndroid) ...const [
            LiveNotificationSection(kind: LiveNotificationKind.courseLive),
            LiveNotificationSection(kind: LiveNotificationKind.flymeLive),
          ],
          NotificationSettingItem(
            icon: Icons.book_outlined,
            title: l10n.courseReminder,
            subtitle: courseDurations
                .firstWhere(
                  (e) => e.value == settings.reminderMinutes,
                  orElse: () => courseDurations[0],
                )
                .label,
            onTap: () => showNotificationDurationPicker<int>(
              context,
              title: l10n.courseReminderTime,
              options: courseDurations,
              currentValue: settings.reminderMinutes,
              onSelected: (v) async {
                if (v != 0) {
                  await ensureNotificationPermissionsIfNeeded(ref);
                }
                await ref.read(settingsProvider.notifier).setReminderMinutes(v);
              },
            ),
          ),
          NotificationSettingItem(
            icon: Icons.assignment_outlined,
            title: l10n.homeworkReminder,
            subtitle: homeworkDurations
                .firstWhere(
                  (e) => e.value == settings.homeworkReminderHours,
                  orElse: () => homeworkDurations[0],
                )
                .label,
            onTap: () => showNotificationDurationPicker<double>(
              context,
              title: l10n.homeworkReminderTime,
              options: homeworkDurations,
              currentValue: settings.homeworkReminderHours,
              onSelected: (v) async {
                if (v != 0) {
                  await ensureNotificationPermissionsIfNeeded(ref);
                }
                await ref
                    .read(settingsProvider.notifier)
                    .setHomeworkReminderHours(v);
              },
            ),
          ),
          if (settings.homeworkReminderHours > 0) ...[
            NotificationSettingItem(
              icon: Icons.tune_rounded,
              title: l10n.homeworkReminderMode,
              subtitle: switch (settings.homeworkReminderMode) {
                HomeworkReminderMode.followCourse =>
                  l10n.homeworkReminderModeFollowCourse,
                HomeworkReminderMode.repeat =>
                  l10n.homeworkReminderModeRepeat,
                HomeworkReminderMode.once => l10n.homeworkReminderModeOnce,
              },
              indent: 16,
              onTap: () => showNotificationDurationPicker<HomeworkReminderMode>(
                context,
                title: l10n.homeworkReminderMode,
                options: homeworkModes,
                currentValue: settings.homeworkReminderMode,
                onSelected: (mode) async {
                  await ensureNotificationPermissionsIfNeeded(ref);
                  await ref
                      .read(settingsProvider.notifier)
                      .setHomeworkReminderMode(mode);
                },
              ),
            ),
            if (settings.homeworkReminderMode ==
                HomeworkReminderMode.repeat) ...[
              NotificationSettingItem(
                icon: Icons.timer_outlined,
                title: l10n.homeworkRepeatInterval,
                subtitle: homeworkRepeatIntervals
                    .firstWhere(
                      (e) => e.value == settings.homeworkRepeatIntervalMinutes,
                      orElse: () => homeworkRepeatIntervals[2],
                    )
                    .label,
                indent: 32,
                onTap: () => showNotificationDurationPicker<int>(
                  context,
                  title: l10n.homeworkRepeatIntervalTime,
                  options: homeworkRepeatIntervals,
                  currentValue: settings.homeworkRepeatIntervalMinutes,
                  onSelected: (val) async {
                    await ref
                        .read(settingsProvider.notifier)
                        .setHomeworkRepeatIntervalMinutes(val);
                  },
                ),
              ),
              NotificationSwitchItem(
                icon: Icons.notification_important_outlined,
                title: l10n.homeworkRemindAfterDue,
                subtitle: l10n.homeworkRemindAfterDueDesc,
                value: settings.homeworkRemindAfterDue,
                indent: 32,
                onChanged: (val) async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setHomeworkRemindAfterDue(val);
                },
              ),
            ],
          ],
          NotificationSettingItem(
            icon: Icons.event_seat_outlined,
            title: l10n.libraryReminder,
            subtitle: courseDurations
                .firstWhere(
                  (e) => e.value == settings.libraryReminderMinutes,
                  orElse: () => courseDurations[0],
                )
                .label,
            onTap: () => showNotificationDurationPicker<int>(
              context,
              title: l10n.libraryReminderTime,
              options: courseDurations,
              currentValue: settings.libraryReminderMinutes,
              onSelected: (v) async {
                if (v != 0) {
                  await ensureNotificationPermissionsIfNeeded(ref);
                }
                await ref
                    .read(settingsProvider.notifier)
                    .setLibraryReminderMinutes(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}
