import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../utils/date_calculator.dart';
import '../utils/week_parser.dart';
import '../utils/course_color_utils.dart';
import 'course_reminder_dialog.dart';
import '../../../core/contracts/backup_contracts.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

Widget _buildCourseDetailRow(
  BuildContext context,
  IconData icon,
  String tooltip,
  String value,
) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Tooltip(
          message: tooltip,
          child: Icon(
            icon,
            size: 18,
            color: context.appColors.textMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            value.isEmpty ? context.l10n.unknown : value,
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    ),
  );
}

List<Widget> _buildCourseInfoRows(BuildContext context, CourseModel course) {
  return [
    _buildCourseDetailRow(
      context,
      Icons.person_outline_rounded,
      context.l10n.teacher,
      course.teacher,
    ),
    _buildCourseDetailRow(
      context,
      Icons.meeting_room_outlined,
      context.l10n.classroom,
      course.classroom,
    ),
    _buildCourseDetailRow(
      context,
      Icons.view_week_outlined,
      context.l10n.weeksLabel,
      formatWeeksLocalized(
        context,
        WeekParser.parseWeeks(course.weeks),
      ),
    ),
    _buildCourseDetailRow(
      context,
      Icons.view_agenda_outlined,
      context.l10n.periodsLabel,
      context.l10n.periodsRange(course.startPeriod, course.endPeriod),
    ),
    _buildCourseDetailRow(
      context,
      Icons.schedule_outlined,
      context.l10n.timeLabel,
      '${DateCalculator.getSectionTime(course.startPeriod)['start']!.format(context)}-'
      '${DateCalculator.getSectionTime(course.endPeriod)['end']!.format(context)}',
    ),
  ];
}

Widget _buildCoursePillAction({
  required BuildContext context,
  required IconData icon,
  required String label,
  required VoidCallback onPressed,
}) {
  return OutlinedButton.icon(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      shape: const StadiumBorder(),
      side: BorderSide(color: context.appColors.borderSubtle),
      backgroundColor: context.appColors.surfaceElevated,
      foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: Icon(
      icon,
      size: 16,
      color: context.appColors.brandPrimary,
    ),
    label: Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

Widget _buildCourseActionPills({
  required BuildContext context,
  required CourseModel course,
  required int weekNumber,
  required VoidCallback onReminderChanged,
  required VoidCallback onColorChanged,
}) {
  return Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _buildCoursePillAction(
          context: context,
          icon: Icons.notifications_outlined,
          label: context.l10n.setReminder,
          onPressed: () {
            showDialog(
              context: context,
              builder: (reminderCtx) => CourseReminderDialog(
                course: course,
                weekNumber: weekNumber,
                onSaved: onReminderChanged,
              ),
            );
          },
        ),
        _buildCoursePillAction(
          context: context,
          icon: Icons.palette_outlined,
          label: context.l10n.changeColor,
          onPressed: () {
            showDialog(
              context: context,
              builder: (pickerContext) => MaterialCourseColorPickerDialog(
                courseName: course.name,
                onColorChanged: onColorChanged,
              ),
            );
          },
        ),
      ],
    ),
  );
}

List<Widget> _buildCourseDialogActions({
  required BuildContext context,
}) {
  return [
    TextButton(
      onPressed: () => Navigator.pop(context),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      child: Text(context.l10n.close),
    ),
  ];
}

/// 单门课程详情弹窗
class SingleCourseDetailDialog extends StatefulWidget {
  final CourseModel course;
  final int weekNumber;
  final VoidCallback onColorChanged;
  final VoidCallback onReminderChanged;

  const SingleCourseDetailDialog({
    super.key,
    required this.course,
    required this.weekNumber,
    required this.onColorChanged,
    required this.onReminderChanged,
  });

  @override
  State<SingleCourseDetailDialog> createState() =>
      _SingleCourseDetailDialogState();
}

class _SingleCourseDetailDialogState extends State<SingleCourseDetailDialog> {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.course.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._buildCourseInfoRows(context, widget.course),
          _buildCourseActionPills(
            context: context,
            course: widget.course,
            weekNumber: widget.weekNumber,
            onReminderChanged: widget.onReminderChanged,
            onColorChanged: () {
              setState(() {});
              widget.onColorChanged();
            },
          ),
        ],
      ),
      actions: _buildCourseDialogActions(context: context),
    );
  }
}

/// 冲突课程浏览弹窗：支持在同时间段多门重叠课程之间切换查看详情
class ConflictingCoursesDialog extends StatefulWidget {
  final CourseModel initialCourse;
  final List<CourseModel> courses;
  final int weekNumber;
  final VoidCallback onColorChanged;
  final VoidCallback onReminderChanged;

  const ConflictingCoursesDialog({
    super.key,
    required this.initialCourse,
    required this.courses,
    required this.weekNumber,
    required this.onColorChanged,
    required this.onReminderChanged,
  });

  @override
  State<ConflictingCoursesDialog> createState() =>
      _ConflictingCoursesDialogState();
}

class _ConflictingCoursesDialogState extends State<ConflictingCoursesDialog> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    final idx = widget.courses.indexOf(widget.initialCourse);
    _selectedIndex = idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.courses[_selectedIndex];

    return AlertDialog(
      title: Text(
        current.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.courses.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(widget.courses.length, (i) {
                  final c = widget.courses[i];
                  final isSel = i == _selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6, bottom: 8),
                    child: ChoiceChip(
                      label: Text(
                        c.name,
                        style: TextStyle(
                          fontSize: 12,
                          color: isSel ? Colors.white : null,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: Theme.of(context).primaryColor,
                      onSelected: (_) => setState(() => _selectedIndex = i),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
          ],
          ..._buildCourseInfoRows(context, current),
          _buildCourseActionPills(
            context: context,
            course: current,
            weekNumber: widget.weekNumber,
            onReminderChanged: widget.onReminderChanged,
            onColorChanged: () {
              setState(() {});
              widget.onColorChanged();
            },
          ),
        ],
      ),
      actions: _buildCourseDialogActions(context: context),
    );
  }
}

/// 基于 https://materialui.co/colors 规范的课程颜色选择弹窗
class MaterialCourseColorPickerDialog extends StatelessWidget {
  final String courseName;
  final VoidCallback onColorChanged;

  const MaterialCourseColorPickerDialog({
    super.key,
    required this.courseName,
    required this.onColorChanged,
  });

  @override
  Widget build(BuildContext context) {
    final currentColor = CourseColorUtils.getColorForCourse(courseName);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.palette, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.l10n.selectCourseColor,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.55,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.start,
                    children: CourseColorUtils.materialColorItems.map((item) {
                      final isCurrent =
                          item.color.toARGB32() == currentColor.toARGB32();
                      final occupyingCourse =
                          CourseColorUtils.getCourseUsingColor(
                        item.color,
                        excludeCourse: courseName,
                      );

                      return InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () async {
                          final conflict = occupyingCourse;
                          await CourseColorUtils.setCourseColor(
                            courseName,
                            item.color,
                            onDirty: () {
                              try {
                                ProviderScope.containerOf(context, listen: false)
                                    .read(backupDirtyNotifierProvider)
                                    .markDirty();
                              } catch (_) {}
                            },
                          );
                          if (context.mounted) {
                            Navigator.pop(context);
                          }
                          onColorChanged();
                          if (conflict != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.l10n.colorSwappedNotice(conflict),
                                ),
                                duration: const Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        child: Tooltip(
                          message: occupyingCourse != null
                              ? '${item.family} ${item.shade} ($occupyingCourse)'
                              : '${item.family} ${item.shade}',
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: item.color,
                              shape: BoxShape.circle,
                            ),
                            child: isCurrent
                                ? const Icon(
                                    Icons.check,
                                    size: 24,
                                    color: Colors.white,
                                  )
                                : (occupyingCourse != null
                                    ? Center(
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      )
                                    : null),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.close),
        ),
      ],
    );
  }
}
