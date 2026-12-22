import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart' hide TimetableRule;
import '../models/timetable_rule_model.dart';
import '../services/timetable_rule_service.dart';
import '../utils/week_parser.dart';
import '../../../core/utils/l10n_extension.dart';
import 'timetable_rule_picker_widgets.dart';

/// Shows the reschedule dialog supporting single-class and whole-day rescheduling.
Future<void> showTimetableRescheduleDialog({
  required BuildContext context,
  required List<CourseModel> currentCourses,
  int currentWeek = 1,
  required VoidCallback onRuleApplied,
}) async {
  int rescheduleMode = 0; // 0: 单门调课, 1: 整天调休

  // 单门调课状态
  final courseNames = currentCourses.map((c) => c.name).toSet().toList()
    ..sort();
  String? singleCourseName = courseNames.isNotEmpty ? courseNames.first : null;
  int singleSlotIndex = 0;
  int singleSourceWeek = currentWeek;
  int singleTargetWeek = currentWeek;
  int singleTargetDayOfWeek = 5;
  int singleTargetPeriodChoice = 0;

  // 整天调休状态
  int wholeSourceWeek = currentWeek;
  int wholeSourceDayOfWeek = 5;
  int wholeTargetWeek = currentWeek;
  int wholeTargetDayOfWeek = 7;
  String wholeDayAction = 'move'; // 'copy', 'move', 'swap'

  final weekdayNames = localizedWeekdayNames(context);
  final periodChoiceNames = {
    0: context.l10n.keepOriginalPeriod,
    1: context.l10n.periodTimeRange(1, 2, '08:00'),
    3: context.l10n.periodTimeRange(3, 4, '10:05'),
    5: context.l10n.periodTimeRange(5, 6, '14:30'),
    7: context.l10n.periodTimeRange(7, 8, '16:35'),
    9: context.l10n.periodTimeRange(9, 10, '19:30'),
    11: context.l10n.periodTimeRange(11, 12, '21:20'),
  };

  await showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;

          final matchingSlots = singleCourseName != null
              ? currentCourses
                  .where((c) => c.name == singleCourseName)
                  .toList()
              : <CourseModel>[];
          if (singleSlotIndex >= matchingSlots.length) {
            singleSlotIndex = 0;
          }
          final CourseModel? activeSlot =
              matchingSlots.isNotEmpty ? matchingSlots[singleSlotIndex] : null;
          final slotDay = activeSlot?.dayOfWeek ?? 1;
          final slotStartP = activeSlot?.startPeriod ?? 1;
          final slotEndP = activeSlot?.endPeriod ?? 2;
          final slotWeeks = activeSlot != null
              ? WeekParser.parseWeeks(activeSlot.weeks)
              : <int>[];
          final singleWeekOptions =
              slotWeeks.isNotEmpty ? (slotWeeks.toList()..sort()) : <int>[];
          final effSingleSourceWeek =
              singleWeekOptions.contains(singleSourceWeek)
                  ? singleSourceWeek
                  : (singleWeekOptions.isNotEmpty
                      ? singleWeekOptions.first
                      : singleSourceWeek);
          final isSingleActiveInWeek = slotWeeks.contains(effSingleSourceWeek);

          final targetStartP = singleTargetPeriodChoice == 0
              ? slotStartP
              : singleTargetPeriodChoice;
          final targetEndP = singleTargetPeriodChoice == 0
              ? slotEndP
              : (singleTargetPeriodChoice + 1);

          final effWholeSourceWeek = wholeSourceWeek.clamp(1, 25);
          final wholeSourceCourses = currentCourses.where((c) {
            if (c.dayOfWeek != wholeSourceDayOfWeek) return false;
            return WeekParser.parseWeeks(c.weeks).contains(effWholeSourceWeek);
          }).toList();

          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.swap_horiz_rounded, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.reschedule,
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
                        buildRuleModeOption(
                          context: context,
                          selected: rescheduleMode == 0,
                          label: context.l10n.rescheduleSingleClass,
                          onTap: () => setState(() => rescheduleMode = 0),
                        ),
                        const SizedBox(width: 8),
                        buildRuleModeOption(
                          context: context,
                          selected: rescheduleMode == 1,
                          label: context.l10n.rescheduleWholeDay,
                          onTap: () => setState(() => rescheduleMode = 1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (rescheduleMode == 0)
                      ..._buildSingleClassFields(
                        context: context,
                        isDark: isDark,
                        courseNames: courseNames,
                        singleCourseName: singleCourseName,
                        matchingSlots: matchingSlots,
                        singleSlotIndex: singleSlotIndex,
                        activeSlot: activeSlot,
                        slotDay: slotDay,
                        slotStartP: slotStartP,
                        slotEndP: slotEndP,
                        singleWeekOptions: singleWeekOptions,
                        effSingleSourceWeek: effSingleSourceWeek,
                        isSingleActiveInWeek: isSingleActiveInWeek,
                        singleTargetWeek: singleTargetWeek,
                        singleTargetDayOfWeek: singleTargetDayOfWeek,
                        singleTargetPeriodChoice: singleTargetPeriodChoice,
                        targetStartP: targetStartP,
                        targetEndP: targetEndP,
                        currentWeek: currentWeek,
                        weekdayNames: weekdayNames,
                        periodChoiceNames: periodChoiceNames,
                        onCourseChanged: (v) {
                          setState(() {
                            singleCourseName = v;
                            singleSlotIndex = 0;
                            final slots = v == null
                                ? <CourseModel>[]
                                : currentCourses
                                    .where((c) => c.name == v)
                                    .toList();
                            final weeks = slots.isNotEmpty
                                ? WeekParser.parseWeeks(slots.first.weeks)
                                : <int>[];
                            singleSourceWeek = weeks.contains(currentWeek)
                                ? currentWeek
                                : (weeks.isNotEmpty
                                    ? weeks.first
                                    : currentWeek);
                            singleTargetWeek = singleSourceWeek;
                          });
                        },
                        onSlotChanged: (v) {
                          setState(() {
                            singleSlotIndex = v ?? 0;
                            final slots = singleCourseName == null
                                ? <CourseModel>[]
                                : currentCourses
                                    .where((c) => c.name == singleCourseName)
                                    .toList();
                            final weeks = (singleSlotIndex < slots.length)
                                ? WeekParser.parseWeeks(
                                    slots[singleSlotIndex].weeks,
                                  )
                                : <int>[];
                            singleSourceWeek = weeks.contains(currentWeek)
                                ? currentWeek
                                : (weeks.isNotEmpty
                                    ? weeks.first
                                    : currentWeek);
                            singleTargetWeek = singleSourceWeek;
                          });
                        },
                        onSourceWeekChanged: (v) {
                          setState(() {
                            singleSourceWeek = v ?? effSingleSourceWeek;
                            singleTargetWeek = singleSourceWeek;
                          });
                        },
                        onTargetWeekChanged: (v) => setState(
                          () => singleTargetWeek = v ?? effSingleSourceWeek,
                        ),
                        onTargetDayChanged: (v) =>
                            setState(() => singleTargetDayOfWeek = v ?? 1),
                        onTargetPeriodChanged: (v) =>
                            setState(() => singleTargetPeriodChoice = v ?? 0),
                      )
                    else
                      ..._buildWholeDayFields(
                        context: context,
                        currentWeek: currentWeek,
                        effWholeSourceWeek: effWholeSourceWeek,
                        wholeSourceDayOfWeek: wholeSourceDayOfWeek,
                        wholeSourceCourses: wholeSourceCourses,
                        wholeTargetWeek: wholeTargetWeek,
                        wholeTargetDayOfWeek: wholeTargetDayOfWeek,
                        wholeDayAction: wholeDayAction,
                        weekdayNames: weekdayNames,
                        onSourceWeekChanged: (v) => setState(
                          () => wholeSourceWeek = v ?? effWholeSourceWeek,
                        ),
                        onSourceDayChanged: (v) =>
                            setState(() => wholeSourceDayOfWeek = v ?? 5),
                        onTargetWeekChanged: (v) => setState(
                          () => wholeTargetWeek = v ?? effWholeSourceWeek,
                        ),
                        onTargetDayChanged: (v) =>
                            setState(() => wholeTargetDayOfWeek = v ?? 7),
                        onActionChanged: (action) =>
                            setState(() => wholeDayAction = action),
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
                  if (rescheduleMode == 0) {
                    if (singleCourseName == null || singleCourseName!.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.l10n.selectCourseFirst)),
                      );
                      return;
                    }
                    if (!isSingleActiveInWeek) {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text(context.l10n.confirmReschedule),
                          content: Text(
                            context.l10n.rescheduleWarnNoCourse(
                              effSingleSourceWeek,
                              singleCourseName!,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: Text(context.l10n.goBack),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(context.l10n.continueAction),
                            ),
                          ],
                        ),
                      );
                      if (confirm != true) return;
                    }

                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    final rule = TimetableRule.createReschedule(
                      sourceWeek: effSingleSourceWeek,
                      sourceDayOfWeek: slotDay,
                      sourceStartPeriod: slotStartP,
                      sourceEndPeriod: slotEndP,
                      targetWeek: singleTargetWeek,
                      targetDayOfWeek: singleTargetDayOfWeek,
                      targetStartPeriod: targetStartP,
                      targetEndPeriod: targetEndP,
                      courseName: singleCourseName,
                      isSwap: false,
                    );
                    await TimetableRuleService().addRule(rule);
                    onRuleApplied();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(context.l10n.rescheduleSaved),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } else {
                    if (wholeSourceCourses.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context.l10n.noCoursesOnDayCannotReschedule,
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    Navigator.pop(ctx);
                    final rule = TimetableRule.createReschedule(
                      sourceWeek: effWholeSourceWeek,
                      sourceDayOfWeek: wholeSourceDayOfWeek,
                      targetWeek: wholeTargetWeek,
                      targetDayOfWeek: wholeTargetDayOfWeek,
                      courseName: null,
                      action: wholeDayAction,
                      isSwap: wholeDayAction == 'swap',
                    );
                    await TimetableRuleService().addRule(rule);
                    onRuleApplied();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(context.l10n.rescheduleDaySaved),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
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

List<Widget> _buildSingleClassFields({
  required BuildContext context,
  required bool isDark,
  required List<String> courseNames,
  required String? singleCourseName,
  required List<CourseModel> matchingSlots,
  required int singleSlotIndex,
  required CourseModel? activeSlot,
  required int slotDay,
  required int slotStartP,
  required int slotEndP,
  required List<int> singleWeekOptions,
  required int effSingleSourceWeek,
  required bool isSingleActiveInWeek,
  required int singleTargetWeek,
  required int singleTargetDayOfWeek,
  required int singleTargetPeriodChoice,
  required int targetStartP,
  required int targetEndP,
  required int currentWeek,
  required List<String> weekdayNames,
  required Map<int, String> periodChoiceNames,
  required ValueChanged<String?> onCourseChanged,
  required ValueChanged<int?> onSlotChanged,
  required ValueChanged<int?> onSourceWeekChanged,
  required ValueChanged<int?> onTargetWeekChanged,
  required ValueChanged<int?> onTargetDayChanged,
  required ValueChanged<int?> onTargetPeriodChanged,
}) {
  if (courseNames.isEmpty) {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          context.l10n.noCoursesSyncFirst,
          style: const TextStyle(color: Colors.grey),
        ),
      ),
    ];
  }

  return [
    DropdownButtonFormField<String>(
      key: ValueKey(singleCourseName),
      isExpanded: true,
      initialValue: singleCourseName,
      decoration: InputDecoration(
        labelText: context.l10n.courseLabel,
        filled: false,
        border: const OutlineInputBorder(),
      ),
      items: courseNames
          .map(
            (name) => DropdownMenuItem(
              value: name,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onCourseChanged,
    ),
    if (matchingSlots.length > 1) ...[
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        key: ValueKey('$singleCourseName-$singleSlotIndex'),
        isExpanded: true,
        initialValue: singleSlotIndex,
        decoration: InputDecoration(
          labelText: context.l10n.classTimeSlot,
          filled: false,
          border: const OutlineInputBorder(),
        ),
        items: List.generate(matchingSlots.length, (idx) {
          final m = matchingSlots[idx];
          return DropdownMenuItem(
            value: idx,
            child: Text(
              context.l10n.originalSlotFormat(
                weekdayNames[m.dayOfWeek],
                m.periods,
                m.weeks,
              ),
              style: const TextStyle(fontSize: 13),
            ),
          );
        }),
        onChanged: onSlotChanged,
      ),
    ] else if (activeSlot != null) ...[
      const SizedBox(height: 6),
      Text(
        context.l10n.usualTimeFormat(
          weekdayNames[slotDay],
          slotStartP,
          slotEndP,
          activeSlot.weeks,
        ),
        style: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.white60 : Colors.black54,
        ),
      ),
    ],
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            key: ValueKey('$singleCourseName-$singleSlotIndex-$effSingleSourceWeek'),
            isExpanded: true,
            initialValue: effSingleSourceWeek,
            decoration: InputDecoration(
              labelText: context.l10n.originalWeek,
              filled: false,
              border: const OutlineInputBorder(),
            ),
            items: singleWeekOptions
                .map(
                  (w) => DropdownMenuItem(
                    value: w,
                    child: Text(
                      '${context.l10n.weekNumbered(w)}${w == currentWeek ? context.l10n.currentWeekSuffix : ''}',
                    ),
                  ),
                )
                .toList(),
            onChanged: onSourceWeekChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(
                color: isDark ? Colors.white24 : Colors.black26,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              context.l10n.originalPeriodSummary(
                weekdayNames[slotDay],
                slotStartP,
                slotEndP,
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ),
      ],
    ),
    if (!isSingleActiveInWeek && activeSlot != null) ...[
      const SizedBox(height: 6),
      Text(
        context.l10n.noClassInWeek(effSingleSourceWeek),
        style: const TextStyle(
          fontSize: 12,
          color: Colors.orange,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
    const SizedBox(height: 16),
    Text(
      context.l10n.rescheduleTo,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: buildWeekDropdown(
            context: context,
            label: context.l10n.newWeek,
            value: singleTargetWeek,
            onChanged: onTargetWeekChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: buildWeekdayDropdown(
            label: context.l10n.newWeekday,
            value: singleTargetDayOfWeek,
            weekdayNames: weekdayNames,
            onChanged: onTargetDayChanged,
          ),
        ),
      ],
    ),
    const SizedBox(height: 12),
    DropdownButtonFormField<int>(
      key: ValueKey(singleTargetPeriodChoice),
      isExpanded: true,
      initialValue: singleTargetPeriodChoice,
      decoration: InputDecoration(
        labelText: context.l10n.newPeriod,
        filled: false,
        border: const OutlineInputBorder(),
      ),
      items: periodChoiceNames.entries
          .map(
            (e) => DropdownMenuItem(
              value: e.key,
              child: Text(e.value, style: const TextStyle(fontSize: 13)),
            ),
          )
          .toList(),
      onChanged: onTargetPeriodChanged,
    ),
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
      ),
      child: Text(
        context.l10n.courseSummaryText(
          effSingleSourceWeek,
          singleCourseName ?? '',
          weekdayNames[slotDay],
          slotStartP,
          slotEndP,
          singleTargetWeek,
          weekdayNames[singleTargetDayOfWeek],
          targetStartP,
          targetEndP,
        ),
        style: const TextStyle(fontSize: 12, color: Colors.blue),
      ),
    ),
  ];
}

List<Widget> _buildWholeDayFields({
  required BuildContext context,
  required int currentWeek,
  required int effWholeSourceWeek,
  required int wholeSourceDayOfWeek,
  required List<CourseModel> wholeSourceCourses,
  required int wholeTargetWeek,
  required int wholeTargetDayOfWeek,
  required String wholeDayAction,
  required List<String> weekdayNames,
  required ValueChanged<int?> onSourceWeekChanged,
  required ValueChanged<int?> onSourceDayChanged,
  required ValueChanged<int?> onTargetWeekChanged,
  required ValueChanged<int?> onTargetDayChanged,
  required ValueChanged<String> onActionChanged,
}) {
  return [
    Text(
      context.l10n.rescheduleAway,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 6),
    Row(
      children: [
        Expanded(
          child: buildWeekDropdown(
            context: context,
            label: context.l10n.originalWeek,
            value: effWholeSourceWeek,
            currentWeek: currentWeek,
            onChanged: onSourceWeekChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: buildWeekdayDropdown(
            label: context.l10n.originalWeekday,
            value: wholeSourceDayOfWeek,
            weekdayNames: weekdayNames,
            onChanged: onSourceDayChanged,
          ),
        ),
      ],
    ),
    const SizedBox(height: 6),
    if (wholeSourceCourses.isEmpty)
      Text(
        context.l10n.noCoursesOnDay,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.red,
          fontWeight: FontWeight.bold,
        ),
      ),
    const SizedBox(height: 16),
    Text(
      context.l10n.rescheduleTo,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 6),
    Row(
      children: [
        Expanded(
          child: buildWeekDropdown(
            context: context,
            label: context.l10n.targetWeek,
            value: wholeTargetWeek,
            onChanged: onTargetWeekChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: buildWeekdayDropdown(
            label: context.l10n.targetWeekday,
            value: wholeTargetDayOfWeek,
            weekdayNames: weekdayNames,
            onChanged: onTargetDayChanged,
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    Text(
      context.l10n.rescheduleMethod,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        buildRuleModeOption(
          context: context,
          selected: wholeDayAction == 'copy',
          label: context.l10n.rescheduleCopy,
          onTap: () => onActionChanged('copy'),
        ),
        const SizedBox(width: 8),
        buildRuleModeOption(
          context: context,
          selected: wholeDayAction == 'move',
          label: context.l10n.rescheduleShift,
          onTap: () => onActionChanged('move'),
        ),
        const SizedBox(width: 8),
        buildRuleModeOption(
          context: context,
          selected: wholeDayAction == 'swap',
          label: context.l10n.rescheduleSwap,
          onTap: () => onActionChanged('swap'),
        ),
      ],
    ),
    const SizedBox(height: 6),
    Text(
      wholeDayAction == 'copy'
          ? context.l10n.rescheduleCopyDesc
          : (wholeDayAction == 'swap'
              ? context.l10n.rescheduleSwapDesc
              : context.l10n.rescheduleShiftDesc),
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey,
      ),
    ),
  ];
}
