import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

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
  });

  final JwxtTimetableCellEntry entry;
  final bool showRowLabel;
  final bool showDayLabel;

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

    return JwxtSurfaceCard(
      onTap: () => _showDetailSheet(context),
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
              if (showDayLabel && dayLabel.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                JwxtBadge(text: dayLabel, accent: true),
              ] else if (entry.sectionSlot.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                JwxtBadge(text: entry.sectionSlot, accent: true),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              if (showRowLabel && entry.rowLabel.isNotEmpty)
                _MetaChip(icon: Icons.label_outline, text: entry.rowLabel),
              if (showDayLabel && entry.sectionSlot.isNotEmpty)
                _MetaChip(
                  icon: Icons.schedule_outlined,
                  text: entry.sectionSlot,
                ),
              if (entry.teacher.isNotEmpty)
                _MetaChip(icon: Icons.person_outline, text: entry.teacher),
              if (entry.weeksText.isNotEmpty)
                _MetaChip(
                  icon: Icons.date_range_outlined,
                  text: entry.weeksText,
                ),
              if (entry.classroom.isNotEmpty)
                _MetaChip(
                  icon: Icons.location_on_outlined,
                  text: entry.classroom,
                ),
            ],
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
      value: effectiveValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(borderRadius: AppRadius.button),
        isDense: true,
      ),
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
