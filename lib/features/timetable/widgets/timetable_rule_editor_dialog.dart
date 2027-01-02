import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart' hide TimetableRule;
import '../models/timetable_rule_model.dart';
import '../services/timetable_rule_service.dart';
import '../../../core/utils/l10n_extension.dart';
import 'timetable_rule_picker_widgets.dart';

/// Shows the suspension (停课) rule editor dialog.
Future<void> showTimetableSuspensionDialog({
  required BuildContext context,
  required List<CourseModel> currentCourses,
  int currentWeek = 1,
  required VoidCallback onRuleApplied,
}) async {
  int startWeek = currentWeek;
  int startDayOfWeek = 1;
  int endWeek = currentWeek;
  int endDayOfWeek = 7;
  String? selectedCourseName; // null 代表全部
  bool limitPeriod = false;
  int startPeriod = 1;
  int endPeriod = 2;

  final courseNames = currentCourses.map((c) => c.name).toSet().toList()
    ..sort();
  final weekdayNames = localizedWeekdayNames(context);

  await showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.event_busy_rounded, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.suspension,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: buildWeekDropdown(
                            context: context,
                            label: context.l10n.startWeek,
                            value: startWeek,
                            currentWeek: currentWeek,
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                startWeek = v;
                                if (startWeek * 7 + startDayOfWeek >
                                    endWeek * 7 + endDayOfWeek) {
                                  endWeek = startWeek;
                                  endDayOfWeek = startDayOfWeek;
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: buildWeekdayDropdown(
                            label: context.l10n.weekday,
                            value: startDayOfWeek,
                            weekdayNames: weekdayNames,
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                startDayOfWeek = v;
                                if (startWeek * 7 + startDayOfWeek >
                                    endWeek * 7 + endDayOfWeek) {
                                  endWeek = startWeek;
                                  endDayOfWeek = startDayOfWeek;
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: buildWeekDropdown(
                            context: context,
                            label: context.l10n.endWeek,
                            value: endWeek,
                            currentWeek: currentWeek,
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                endWeek = v;
                                if (endWeek * 7 + endDayOfWeek <
                                    startWeek * 7 + startDayOfWeek) {
                                  startWeek = endWeek;
                                  startDayOfWeek = endDayOfWeek;
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: buildWeekdayDropdown(
                            label: context.l10n.weekday,
                            value: endDayOfWeek,
                            weekdayNames: weekdayNames,
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                endDayOfWeek = v;
                                if (endWeek * 7 + endDayOfWeek <
                                    startWeek * 7 + startDayOfWeek) {
                                  startWeek = endWeek;
                                  startDayOfWeek = endDayOfWeek;
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      key: ValueKey(selectedCourseName),
                      isExpanded: true,
                      initialValue: selectedCourseName,
                      decoration: InputDecoration(
                        labelText: context.l10n.courseLabel,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(context.l10n.allCourses),
                        ),
                        ...courseNames.map(
                          (name) =>
                              DropdownMenuItem(value: name, child: Text(name)),
                        ),
                      ],
                      onChanged: (v) => setState(() => selectedCourseName = v),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.l10n.specifyPeriods,
                        style: const TextStyle(fontSize: 14),
                      ),
                      value: limitPeriod,
                      onChanged: (v) =>
                          setState(() => limitPeriod = v ?? false),
                    ),
                    if (limitPeriod)
                      Row(
                        children: [
                          Expanded(
                            child: buildPeriodDropdown(
                              context: context,
                              label: context.l10n.startPeriod,
                              value: startPeriod,
                              onChanged: (v) {
                                setState(() {
                                  startPeriod = v ?? 1;
                                  if (startPeriod > endPeriod) {
                                    endPeriod = startPeriod;
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: buildPeriodDropdown(
                              context: context,
                              label: context.l10n.endPeriod,
                              value: endPeriod,
                              onChanged: (v) {
                                setState(() {
                                  endPeriod = v ?? 2;
                                  if (endPeriod < startPeriod) {
                                    startPeriod = endPeriod;
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final rule = TimetableRule.createSuspension(
                    startWeek: startWeek,
                    endWeek: endWeek,
                    startDayOfWeek: startDayOfWeek,
                    endDayOfWeek: endDayOfWeek,
                    courseName: selectedCourseName,
                    startPeriod: limitPeriod ? startPeriod : null,
                    endPeriod: limitPeriod ? endPeriod : null,
                  );
                  await TimetableRuleService().addRule(rule);
                  onRuleApplied();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.suspensionSaved),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: Text(context.l10n.save),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Shows the custom course (手动添加课程) rule editor dialog.
Future<void> showTimetableCustomCourseDialog({
  required BuildContext context,
  int currentWeek = 1,
  required VoidCallback onRuleApplied,
}) async {
  final nameController = TextEditingController();
  final teacherController = TextEditingController();
  final roomController = TextEditingController();
  int startWeek = currentWeek;
  int endWeek = (currentWeek + 15).clamp(1, 25);
  int dayOfWeek = 1;
  int startPeriod = 1;
  int endPeriod = 2;

  final weekdayNames = localizedWeekdayNames(context);

  await showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Row(
              children: [
                const Icon(
                  Icons.add_circle_outline_rounded,
                  color: Colors.green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.addCourseTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: context.l10n.courseNameLabel,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: teacherController,
                      decoration: InputDecoration(
                        labelText: context.l10n.teacherOptional,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: roomController,
                      decoration: InputDecoration(
                        labelText: context.l10n.classroomOptional,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: buildWeekDropdown(
                            context: context,
                            label: context.l10n.startWeek,
                            value: startWeek,
                            onChanged: (v) =>
                                setState(() => startWeek = v ?? 1),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: buildWeekDropdown(
                            context: context,
                            label: context.l10n.endWeek,
                            value: endWeek,
                            onChanged: (v) =>
                                setState(() => endWeek = v ?? 16),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    buildWeekdayDropdown(
                      label: context.l10n.weekday,
                      value: dayOfWeek,
                      weekdayNames: weekdayNames,
                      onChanged: (v) => setState(() => dayOfWeek = v ?? 1),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: buildPeriodDropdown(
                            context: context,
                            label: context.l10n.startPeriod,
                            value: startPeriod,
                            onChanged: (v) {
                              setState(() {
                                startPeriod = v ?? 1;
                                if (endPeriod < startPeriod) {
                                  endPeriod = startPeriod;
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: buildPeriodDropdown(
                            context: context,
                            label: context.l10n.endPeriod,
                            value: endPeriod,
                            onChanged: (v) {
                              setState(() {
                                endPeriod = v ?? startPeriod;
                                if (endPeriod < startPeriod) {
                                  startPeriod = endPeriod;
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () async {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.pleaseEnterCourseName),
                      ),
                    );
                    return;
                  }

                  Navigator.pop(ctx);
                  final weeksStr = startWeek == endWeek
                      ? '$startWeek(周)'
                      : '$startWeek-$endWeek(周)';
                  final periodsStr = startPeriod == endPeriod
                      ? startPeriod.toString().padLeft(2, '0')
                      : '${startPeriod.toString().padLeft(2, '0')}-${endPeriod.toString().padLeft(2, '0')}';

                  final course = CourseModel(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    teacher: teacherController.text.trim(),
                    classroom: roomController.text.trim(),
                    weeks: weeksStr,
                    periods: periodsStr,
                    dayOfWeek: dayOfWeek,
                    startPeriod: startPeriod,
                    endPeriod: endPeriod,
                  );

                  final rule = TimetableRule.createCustomCourse(course: course);
                  await TimetableRuleService().addRule(rule);
                  onRuleApplied();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.addedToTimetable),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: Text(context.l10n.add),
              ),
            ],
          );
        },
      );
    },
  );
}
