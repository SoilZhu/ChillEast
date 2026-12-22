import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

/// Returns localized weekday names indexed 1..7 (index 0 is empty).
List<String> localizedWeekdayNames(BuildContext context) {
  return [
    '',
    context.l10n.weekdayMon,
    context.l10n.weekdayTue,
    context.l10n.weekdayWed,
    context.l10n.weekdayThu,
    context.l10n.weekdayFri,
    context.l10n.weekdaySat,
    context.l10n.weekdaySun,
  ];
}

/// Action tile used inside the timetable rule action bottom sheet.
Widget buildRuleActionTile({
  required IconData icon,
  required Color iconColor,
  required String title,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: iconColor.withValues(alpha: 0.15),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
          ),
        ],
      ),
    ),
  );
}

/// Filter chip style option used in timetable rule dialogs.
Widget buildRuleModeOption({
  required BuildContext context,
  required bool selected,
  required String label,
  required VoidCallback onTap,
}) {
  final primary = Theme.of(context).primaryColor;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected
                ? primary
                : (isDark ? Colors.white24 : const Color(0xFFDADCE0)),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: selected
                ? primary
                : (isDark ? Colors.white70 : Colors.black87),
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    ),
  );
}

/// Reusable week selector dropdown (weeks 1..25).
Widget buildWeekDropdown({
  required BuildContext context,
  required String label,
  required int value,
  int? currentWeek,
  required ValueChanged<int?> onChanged,
}) {
  return DropdownButtonFormField<int>(
    key: ValueKey(value),
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      filled: false,
      border: const OutlineInputBorder(),
    ),
    items: List.generate(
      25,
      (i) {
        final week = i + 1;
        final suffix =
            currentWeek != null && week == currentWeek
                ? context.l10n.currentWeekSuffix
                : '';
        return DropdownMenuItem(
          value: week,
          child: Text('${context.l10n.weekNumbered(week)}$suffix'),
        );
      },
    ),
    onChanged: onChanged,
  );
}

/// Reusable weekday selector dropdown (1..7).
Widget buildWeekdayDropdown({
  required String label,
  required int value,
  required List<String> weekdayNames,
  required ValueChanged<int?> onChanged,
}) {
  return DropdownButtonFormField<int>(
    key: ValueKey(value),
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      filled: false,
      border: const OutlineInputBorder(),
    ),
    items: List.generate(
      7,
      (i) => DropdownMenuItem(
        value: i + 1,
        child: Text(weekdayNames[i + 1]),
      ),
    ),
    onChanged: onChanged,
  );
}

/// Reusable period selector dropdown (1..12).
Widget buildPeriodDropdown({
  required BuildContext context,
  required String label,
  required int value,
  required ValueChanged<int?> onChanged,
}) {
  return DropdownButtonFormField<int>(
    key: ValueKey(value),
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      filled: false,
      border: const OutlineInputBorder(),
    ),
    items: List.generate(
      12,
      (i) => DropdownMenuItem(
        value: i + 1,
        child: Text(context.l10n.periodNumbered(i + 1)),
      ),
    ),
    onChanged: onChanged,
  );
}
