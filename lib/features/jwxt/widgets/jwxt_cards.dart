import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';

/// Flat bordered surface card matching Library / Sunshine design language.
class JwxtSurfaceCard extends StatelessWidget {
  const JwxtSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final body = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Material(
        color: Colors.transparent,
        child: onTap == null
            ? body
            : InkWell(
                borderRadius: AppRadius.card,
                onTap: onTap,
                child: body,
              ),
      ),
    );
  }
}

/// Compact rounded badge used for section slots, credits, and status labels.
class JwxtBadge extends StatelessWidget {
  const JwxtBadge({
    super.key,
    required this.text,
    this.accent = false,
  });

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: accent
            ? colors.brandPrimary.withValues(alpha: 0.12)
            : colors.surfaceSubtle,
        borderRadius: AppRadius.card,
      ),
      child: Text(
        text,
        style: textTheme.labelSmall?.copyWith(
          color: accent ? colors.brandPrimary : colors.textMuted,
          fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

/// Course card for personal and matrix timetables, with detail bottom sheet.
class JwxtCourseCard extends StatelessWidget {
  const JwxtCourseCard({
    super.key,
    required this.entry,
    this.showRowLabel = false,
    this.showDayLabel = false,
    this.compact = false,
    this.showDetailOnTap = true,
  });

  final JwxtTimetableCellEntry entry;
  final bool showRowLabel;
  final bool showDayLabel;
  final bool compact;
  final bool showDetailOnTap;

  static const List<String> _dayNames = [
    '',
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final dayLabel = entry.dayOfWeek >= 1 && entry.dayOfWeek <= 7
        ? _dayNames[entry.dayOfWeek]
        : '';
    final badgeText = (showDayLabel && dayLabel.isNotEmpty)
        ? dayLabel
        : entry.sectionSlot;

    final metaItems = <Widget>[
      if (showRowLabel && entry.rowLabel.isNotEmpty)
        _MetaChip(icon: Icons.label_outline, text: entry.rowLabel),
      if (showDayLabel && entry.sectionSlot.isNotEmpty)
        _MetaChip(icon: Icons.schedule_outlined, text: entry.sectionSlot),
      if (entry.teacher.isNotEmpty)
        _MetaChip(icon: Icons.person_outline, text: entry.teacher),
      if (entry.weeksText.isNotEmpty)
        _MetaChip(icon: Icons.date_range_outlined, text: entry.weeksText),
      if (entry.classroom.isNotEmpty)
        _MetaChip(icon: Icons.location_on_outlined, text: entry.classroom),
    ];

    if (compact) {
      final compactBadgeText = badgeText.split(RegExp(r'\s+')).first;
      return JwxtSurfaceCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: showDetailOnTap ? () => _showDetailSheet(context) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    entry.courseName,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (compactBadgeText.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.sm),
                  JwxtBadge(text: compactBadgeText, accent: true),
                ],
              ],
            ),
            if (metaItems.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: metaItems,
              ),
            ],
            if (entry.classesText.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                entry.classesText,
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      );
    }

    return JwxtSurfaceCard(
      onTap: showDetailOnTap ? () => _showDetailSheet(context) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 18,
                margin: const EdgeInsets.only(top: 2, right: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.brandPrimary,
                  borderRadius: AppRadius.card,
                ),
              ),
              Expanded(
                child: Text(
                  entry.courseName,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (badgeText.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                JwxtBadge(text: badgeText, accent: true),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: metaItems,
          ),
          if (entry.classesText.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              entry.classesText,
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  void _showDetailSheet(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.courseName,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (entry.courseCode.isNotEmpty)
                _DetailRow(label: '课程编号', value: entry.courseCode),
              if (entry.rowLabel.isNotEmpty)
                _DetailRow(label: '归属 / 节次', value: entry.rowLabel),
              if (entry.sectionSlot.isNotEmpty &&
                  entry.sectionSlot != entry.rowLabel)
                _DetailRow(label: '节次', value: entry.sectionSlot),
              if (entry.weeksText.isNotEmpty)
                _DetailRow(label: '周次', value: entry.weeksText),
              if (entry.teacher.isNotEmpty)
                _DetailRow(label: '教师', value: entry.teacher),
              if (entry.classroom.isNotEmpty)
                _DetailRow(label: '教室', value: entry.classroom),
              if (entry.classesText.isNotEmpty)
                _DetailRow(label: '班级', value: entry.classesText),
              if (entry.rawText.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  entry.rawText,
                  style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.textMuted),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            ),
          ),
          Expanded(
            child: Text(value, style: textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// Unified outlined input decoration matching the JWXT focused green style.
InputDecoration jwxtInputDecoration(
  BuildContext context, {
  String? labelText,
  String? hintText,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  final colors = context.appColors;
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    isDense: true,
    floatingLabelStyle: TextStyle(color: colors.brandPrimary),
    border: const OutlineInputBorder(borderRadius: AppRadius.button),
    enabledBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.borderSubtle),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.brandPrimary, width: 1.5),
    ),
  );
}

/// Compact dropdown bound to [JwxtOption] items.
class JwxtOptionDropdown extends StatelessWidget {
  const JwxtOptionDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<JwxtOption> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveValue =
        options.any((o) => o.value == value) ? value : options.first.value;
    return DropdownButtonFormField<String>(
      key: ValueKey(effectiveValue),
      initialValue: effectiveValue,
      isExpanded: true,
      decoration: jwxtInputDecoration(context, labelText: label),
      items: [
        for (final opt in options)
          DropdownMenuItem<String>(
            value: opt.value,
            child: Text(opt.label, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

/// Shared weekday-grouped two-column waterfall layout for JWXT timetables.
class JwxtDayGroupedTimetable extends StatelessWidget {
  const JwxtDayGroupedTimetable({
    super.key,
    required this.entries,
    this.showRowLabel = false,
  });

  final List<JwxtTimetableCellEntry> entries;
  final bool showRowLabel;

  static const Map<int, String> _dayLabels = {
    0: '无课表课程',
    1: '星期一',
    2: '星期二',
    3: '星期三',
    4: '星期四',
    5: '星期五',
    6: '星期六',
    7: '星期日',
  };

  @override
  Widget build(BuildContext context) {
    final grouped = <int, List<JwxtTimetableCellEntry>>{};
    for (final entry in entries) {
      grouped.putIfAbsent(entry.dayOfWeek, () => []).add(entry);
    }
    for (final list in grouped.values) {
      list.sort(_compareByTime);
    }
    final days = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 0) return 1;
        if (b == 0) return -1;
        return a.compareTo(b);
      });

    if (days.length == 1) {
      return _DayGroupColumn(
        label: _labelForDay(days.first),
        entries: grouped[days.first]!,
        compact: false,
        showRowLabel: showRowLabel,
      );
    }

    final left = <Widget>[];
    final right = <Widget>[];
    var leftWeight = 0;
    var rightWeight = 0;

    for (final day in days) {
      final dayEntries = grouped[day]!;
      final section = Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: _DayGroupColumn(
          label: _labelForDay(day),
          entries: dayEntries,
          compact: true,
          showRowLabel: showRowLabel,
        ),
      );
      final weight = dayEntries.length + 1;
      if (leftWeight <= rightWeight) {
        left.add(section);
        leftWeight += weight;
      } else {
        right.add(section);
        rightWeight += weight;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: left,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: right,
          ),
        ),
      ],
    );
  }

  String _labelForDay(int day) => _dayLabels[day] ?? '第 $day 天';

  static final RegExp _clockRe = RegExp(r'(\d{1,2}):(\d{2})');
  static final RegExp _sectionRangeRe = RegExp(r'\[(\d{1,2})');
  static final RegExp _bigSectionRe = RegExp(r'第([一二三四五六七八九十\d]+)大节');
  static const Map<String, int> _cnDigits = {
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
  };

  static int _compareByTime(
    JwxtTimetableCellEntry a,
    JwxtTimetableCellEntry b,
  ) {
    final timeCmp = _timeSortKey(a).compareTo(_timeSortKey(b));
    if (timeCmp != 0) return timeCmp;
    final secCmp = _sectionStartKey(a).compareTo(_sectionStartKey(b));
    if (secCmp != 0) return secCmp;
    return a.courseName.compareTo(b.courseName);
  }

  static int _timeSortKey(JwxtTimetableCellEntry entry) {
    final sources = [entry.sectionSlot, entry.rowLabel];
    for (final s in sources) {
      final match = _clockRe.firstMatch(s);
      if (match != null) {
        final h = int.parse(match.group(1)!);
        final m = int.parse(match.group(2)!);
        return h * 60 + m;
      }
    }
    final sec = _sectionStartKey(entry);
    if (sec < 10000) return 10000 + sec;
    for (final s in sources) {
      final match = _bigSectionRe.firstMatch(s);
      if (match != null) {
        final token = match.group(1)!;
        final n = int.tryParse(token) ?? _cnDigits[token];
        if (n != null) return 20000 + n;
      }
    }
    return 1 << 30;
  }

  static int _sectionStartKey(JwxtTimetableCellEntry entry) {
    final match = _sectionRangeRe.firstMatch(entry.weeksText);
    if (match != null) return int.parse(match.group(1)!);
    return 10000;
  }
}

class _DayGroupColumn extends StatelessWidget {
  const _DayGroupColumn({
    required this.label,
    required this.entries,
    required this.compact,
    required this.showRowLabel,
  });

  final String label;
  final List<JwxtTimetableCellEntry> entries;
  final bool compact;
  final bool showRowLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: label),
        for (final item in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: JwxtCourseCard(
              entry: item,
              compact: compact,
              showRowLabel: showRowLabel,
              showDetailOnTap: false,
            ),
          ),
      ],
    );
  }
}
