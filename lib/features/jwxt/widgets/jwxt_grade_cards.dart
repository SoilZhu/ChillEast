import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import 'jwxt_cards.dart';

/// 教务成绩查询汇总卡片（仅在官方返回汇总数据时展示）。
class JwxtGradeSummaryCard extends StatelessWidget {
  const JwxtGradeSummaryCard({
    super.key,
    required this.summary,
  });

  final JwxtGradeSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    Widget metric(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                value.isEmpty ? '-' : value,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        );

    return JwxtSurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          metric('门数', summary.courseCount),
          metric('总学分', summary.totalCredits),
          metric('绩点', summary.averageGpa),
          metric('平均成绩', summary.averageScore),
        ],
      ),
    );
  }
}

/// 教务成绩列表项卡片，点击弹出完整 16 字段详情。
class JwxtGradeCard extends StatelessWidget {
  const JwxtGradeCard({
    super.key,
    required this.item,
    required this.showSemester,
  });

  final JwxtGradeItem item;
  final bool showSemester;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final scoreColor = theme.colorScheme.onSurface;

    final secondaryParts = [
      if (item.courseNature.isNotEmpty) item.courseNature,
      if (item.courseCode.isNotEmpty) item.courseCode,
    ];
    final isNonNormalExam =
        item.examNature.isNotEmpty && item.examNature != '正常考试';

    return JwxtSurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      onTap: () => showJwxtGradeDetailSheet(context, item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.courseName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                item.score.isEmpty ? '-' : item.score,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                  color: scoreColor,
                ),
              ),
            ],
          ),
          if (secondaryParts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              secondaryParts.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.credits.isNotEmpty)
                Text(
                  '学分: ${item.credits}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              if (item.gpa.isNotEmpty)
                Text(
                  '绩点: ${item.gpa}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              if (showSemester)
                Text(
                  item.semester,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              if (isNonNormalExam)
                JwxtBadge(text: item.examNature, accent: true)
              else if (item.examNature.isNotEmpty)
                Text(
                  item.examNature,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              if (item.dailyScore.isNotEmpty)
                Text(
                  '平时: ${item.dailyScore}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              if (item.finalScore.isNotEmpty)
                Text(
                  '期末: ${item.finalScore}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 弹出教务成绩全部 16 个官方字段的底部详情。
void showJwxtGradeDetailSheet(BuildContext context, JwxtGradeItem item) {
  final colors = context.appColors;
  final fields = <(String, String)>[
    ('序号', item.index),
    ('开课学期', item.semester),
    ('课程编号', item.courseCode),
    ('课程名称', item.courseName),
    ('成绩', item.score),
    ('平时成绩', item.dailyScore),
    ('期末成绩', item.finalScore),
    ('成绩标识', item.scoreFlag),
    ('学分', item.credits),
    ('总学时', item.totalHours),
    ('绩点', item.gpa),
    ('补重学期', item.makeupSemester),
    ('考核方式', item.assessmentMethod),
    ('考试性质', item.examNature),
    ('课程属性', item.courseAttribute),
    ('课程性质', item.courseNature),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final textTheme = theme.textTheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.courseName,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      item.score.isEmpty ? '-' : item.score,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.borderSubtle),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  itemCount: fields.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) {
                    final (label, value) = fields[i];
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 88,
                          child: Text(
                            label,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            value.isEmpty ? '-' : value,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
