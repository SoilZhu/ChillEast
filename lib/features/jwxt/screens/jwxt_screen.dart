import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../providers/jwxt_provider.dart';
import '../widgets/jwxt_extra_tabs.dart';
import '../widgets/jwxt_grades_tab.dart';
import '../widgets/jwxt_matrix_query_tab.dart';
import '../widgets/jwxt_personal_tab.dart';

/// 强智教务系统入口页（分组网格入口，各功能页面收至下一级）
class JwxtScreen extends StatelessWidget {
  const JwxtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    final groups = <_JwxtEntryGroup>[
      _JwxtEntryGroup(
        title: '课表查询',
        items: [
          _JwxtEntryItem(
            title: '理论课表',
            icon: Icons.calendar_view_week_outlined,
            color: colors.brandPrimary,
            builder: (_) => const JwxtPersonalTimetableTab(),
          ),
          _JwxtEntryItem(
            title: '班级课表',
            icon: Icons.groups_outlined,
            color: colors.info,
            builder: (_) =>
                const JwxtMatrixQueryTab(kind: JwxtMatrixKind.classRoom),
          ),
          _JwxtEntryItem(
            title: '教师课表',
            icon: Icons.person_search_outlined,
            color: colors.warning,
            builder: (_) =>
                const JwxtMatrixQueryTab(kind: JwxtMatrixKind.teacher),
          ),
          _JwxtEntryItem(
            title: '教室课表',
            icon: Icons.meeting_room_outlined,
            color: colors.success,
            builder: (_) =>
                const JwxtMatrixQueryTab(kind: JwxtMatrixKind.classroom),
          ),
          _JwxtEntryItem(
            title: '课程课表',
            icon: Icons.menu_book_outlined,
            color: AppPalette.emailApply,
            builder: (_) =>
                const JwxtMatrixQueryTab(kind: JwxtMatrixKind.course),
          ),
        ],
      ),
      _JwxtEntryGroup(
        title: '教学管理',
        items: [
          _JwxtEntryItem(
            title: '成绩查询',
            icon: Icons.grade_outlined,
            color: colors.success,
            builder: (_) => const JwxtGradesTab(),
          ),
          _JwxtEntryItem(
            title: '调课查询',
            icon: Icons.swap_horiz_outlined,
            color: colors.danger,
            builder: (_) => const JwxtAdjustmentsTab(),
          ),
          _JwxtEntryItem(
            title: '培养方案',
            icon: Icons.account_tree_outlined,
            color: AppPalette.jwxt,
            invalidateTrainingProgram: true,
            builder: (_) => const JwxtTrainingProgramTab(),
          ),
          _JwxtEntryItem(
            title: '计划执行',
            icon: Icons.fact_check_outlined,
            color: colors.brandPrimary,
            builder: (_) => const JwxtTrainingPlanExecutionTab(),
          ),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('教务系统'),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int gi = 0; gi < groups.length; gi++) ...[
              if (gi > 0) const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                child: Text(
                  groups[gi].title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                  ),
                ),
              ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 52,
                ),
                itemCount: groups[gi].items.length,
                itemBuilder: (context, index) {
                  final item = groups[gi].items[index];
                  return _JwxtEntryCard(
                    title: item.title,
                    icon: item.icon,
                    color: item.color,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _JwxtDetailScreen(item: item),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _JwxtEntryGroup {
  const _JwxtEntryGroup({
    required this.title,
    required this.items,
  });

  final String title;
  final List<_JwxtEntryItem> items;
}

class _JwxtEntryItem {
  const _JwxtEntryItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.builder,
    this.invalidateTrainingProgram = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
  final bool invalidateTrainingProgram;
}

class _JwxtEntryCard extends StatelessWidget {
  const _JwxtEntryCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.borderSubtle,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md + 2,
              vertical: 10,
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 强智教务系统成绩查询独立页面（供其他入口直接打开）。
class JwxtGradesScreen extends StatelessWidget {
  const JwxtGradesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return _JwxtDetailScreen(
      item: _JwxtEntryItem(
        title: '成绩查询',
        icon: Icons.grade_outlined,
        color: colors.success,
        builder: (_) => const JwxtGradesTab(),
      ),
    );
  }
}

class _JwxtDetailScreen extends ConsumerWidget {
  const _JwxtDetailScreen({required this.item});

  final _JwxtEntryItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(item.title),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              if (item.invalidateTrainingProgram) {
                ref.invalidate(jwxtTrainingProgramProvider);
              } else {
                ref.read(jwxtRefreshTickProvider.notifier).state++;
              }
            },
          ),
        ],
      ),
      body: item.builder(context),
    );
  }
}
