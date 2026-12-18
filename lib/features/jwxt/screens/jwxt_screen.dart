import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../providers/jwxt_provider.dart';
import '../widgets/jwxt_extra_tabs.dart';
import '../widgets/jwxt_matrix_query_tab.dart';
import '../widgets/jwxt_personal_tab.dart';

/// 强智教务系统原生入口（学期理论课表、班级/教师/教室/课程课表、调课查询、培养方案、计划执行）
class JwxtScreen extends ConsumerWidget {
  const JwxtScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return DefaultTabController(
      length: 8,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('教务系统'),
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: '刷新',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.read(jwxtRefreshTickProvider.notifier).state++;
                ref.invalidate(jwxtTrainingProgramProvider);
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: colors.brandPrimary,
            labelColor: colors.brandPrimary,
            unselectedLabelColor: colors.textMuted,
            dividerColor: colors.borderSubtle,
            tabs: const [
              Tab(text: '理论课表'),
              Tab(text: '班级课表'),
              Tab(text: '教师课表'),
              Tab(text: '教室课表'),
              Tab(text: '课程课表'),
              Tab(text: '调课查询'),
              Tab(text: '培养方案'),
              Tab(text: '计划执行'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            JwxtPersonalTimetableTab(),
            JwxtMatrixQueryTab(kind: JwxtMatrixKind.classRoom),
            JwxtMatrixQueryTab(kind: JwxtMatrixKind.teacher),
            JwxtMatrixQueryTab(kind: JwxtMatrixKind.classroom),
            JwxtMatrixQueryTab(kind: JwxtMatrixKind.course),
            JwxtAdjustmentsTab(),
            JwxtTrainingProgramTab(),
            JwxtTrainingPlanExecutionTab(),
          ],
        ),
      ),
    );
  }
}
