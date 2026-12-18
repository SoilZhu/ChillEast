import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../utils/date_calculator.dart';
import '../../../core/utils/l10n_extension.dart';
import 'timetable_rule_editor_dialog.dart';
import 'timetable_rule_list_sheet.dart';
import 'timetable_rule_picker_widgets.dart';
import 'timetable_rule_reschedule_dialog.dart';

/// 课表规则操作管理组件
class TimetableRuleDialogs {
  /// 底部菜单：选择要执行的规则操作
  static Future<void> showActionMenu({
    required BuildContext context,
    required List<CourseModel> currentCourses,
    DateTime? firstWeekMonday,
    required VoidCallback onRuleApplied,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentWeek = firstWeekMonday != null
        ? DateCalculator.getCurrentWeekNumber(firstWeekMonday).clamp(1, 25)
        : 1;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.54),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                buildRuleActionTile(
                  icon: Icons.swap_horiz_rounded,
                  iconColor: Colors.blue,
                  title: context.l10n.reschedule,
                  onTap: () {
                    Navigator.pop(ctx);
                    showRescheduleDialog(
                      context: context,
                      currentCourses: currentCourses,
                      currentWeek: currentWeek,
                      onRuleApplied: onRuleApplied,
                    );
                  },
                ),
                buildRuleActionTile(
                  icon: Icons.event_busy_rounded,
                  iconColor: Colors.orange,
                  title: context.l10n.suspension,
                  onTap: () {
                    Navigator.pop(ctx);
                    showSuspensionDialog(
                      context: context,
                      currentCourses: currentCourses,
                      currentWeek: currentWeek,
                      onRuleApplied: onRuleApplied,
                    );
                  },
                ),
                buildRuleActionTile(
                  icon: Icons.add_circle_outline_rounded,
                  iconColor: Colors.green,
                  title: context.l10n.addCourse,
                  onTap: () {
                    Navigator.pop(ctx);
                    showCustomCourseDialog(
                      context: context,
                      currentWeek: currentWeek,
                      onRuleApplied: onRuleApplied,
                    );
                  },
                ),
                buildRuleActionTile(
                  icon: Icons.rule_folder_outlined,
                  iconColor: Colors.redAccent,
                  title: context.l10n.myAdjustments,
                  onTap: () {
                    Navigator.pop(ctx);
                    showRulesListDialog(
                      context: context,
                      onRuleApplied: onRuleApplied,
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 1. 调休/调课对话框 (支持单门课程调课与整日调休)
  static Future<void> showRescheduleDialog({
    required BuildContext context,
    required List<CourseModel> currentCourses,
    int currentWeek = 1,
    required VoidCallback onRuleApplied,
  }) =>
      showTimetableRescheduleDialog(
        context: context,
        currentCourses: currentCourses,
        currentWeek: currentWeek,
        onRuleApplied: onRuleApplied,
      );

  /// 2. 停课对话框
  static Future<void> showSuspensionDialog({
    required BuildContext context,
    required List<CourseModel> currentCourses,
    int currentWeek = 1,
    required VoidCallback onRuleApplied,
  }) =>
      showTimetableSuspensionDialog(
        context: context,
        currentCourses: currentCourses,
        currentWeek: currentWeek,
        onRuleApplied: onRuleApplied,
      );

  /// 3. 手动添加课程对话框
  static Future<void> showCustomCourseDialog({
    required BuildContext context,
    int currentWeek = 1,
    required VoidCallback onRuleApplied,
  }) =>
      showTimetableCustomCourseDialog(
        context: context,
        currentWeek: currentWeek,
        onRuleApplied: onRuleApplied,
      );

  /// 4. 删除规则对话框
  static Future<void> showRulesListDialog({
    required BuildContext context,
    required VoidCallback onRuleApplied,
  }) =>
      showTimetableRulesListDialog(
        context: context,
        onRuleApplied: onRuleApplied,
      );
}
