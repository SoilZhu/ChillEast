import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/jwxt_provider.dart';
import 'jwxt_cards.dart';

/// 调课查询 Tab
class JwxtAdjustmentsTab extends ConsumerStatefulWidget {
  const JwxtAdjustmentsTab({super.key});

  @override
  ConsumerState<JwxtAdjustmentsTab> createState() => _JwxtAdjustmentsTabState();
}

class _JwxtAdjustmentsTabState extends ConsumerState<JwxtAdjustmentsTab> {
  String _semester = '2026-2027-1';
  List<JwxtOption> _semesters = const [];
  bool _loading = false;
  String? _error;
  List<JwxtScheduleAdjustment>? _items;

  @override
  void initState() {
    super.initState();
    Future.microtask(_initAndLoad);
  }

  Future<void> _initAndLoad() async {
    try {
      final opts = await ref.read(jwxtGatewayProvider).fetchAdjustmentOptions();
      if (mounted && opts.semesters.isNotEmpty) {
        setState(() {
          _semesters = opts.semesters;
          if (opts.defaultSemester.isNotEmpty) {
            _semester = opts.defaultSemester;
          }
        });
      }
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    if (_semester.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(jwxtGatewayProvider)
          .fetchScheduleAdjustments(semester: _semester);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final semesters = _semesters.isNotEmpty
        ? _semesters
        : [JwxtOption(value: _semester, label: _semester)];

    return RefreshIndicator(
      color: colors.brandPrimary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          JwxtSurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: JwxtOptionDropdown(
                    label: '学年学期',
                    value: _semester,
                    options: semesters,
                    onChanged: (v) {
                      setState(() => _semester = v);
                      _load();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.brandPrimary,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.button,
                    ),
                  ),
                  onPressed: _loading ? null : _load,
                  child: const Text('查询'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_loading)
            const AppLoadingState(label: '正在加载调课记录...')
          else if (_error != null)
            AppErrorState(message: _error!, onRetry: _load)
          else if (_items == null || _items!.isEmpty)
            const AppEmptyState(title: '本学期暂无调课记录')
          else
            for (final item in _items!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: JwxtSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.courseName,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (item.status.isNotEmpty)
                            JwxtBadge(
                              text: item.status,
                              accent: item.status.contains('已'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${item.teacher} · ${item.adjustmentType}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '原：${item.originalTime} ${item.originalLocation}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        '新：${item.newTime} ${item.newLocation}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.brandPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// 培养方案 Tab（按课程体系分组展示学分进度与课程明细）
class JwxtTrainingProgramTab extends ConsumerStatefulWidget {
  const JwxtTrainingProgramTab({super.key});

  @override
  ConsumerState<JwxtTrainingProgramTab> createState() =>
      _JwxtTrainingProgramTabState();
}

class _JwxtTrainingProgramTabState
    extends ConsumerState<JwxtTrainingProgramTab> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static double? _extractProgress(String title) {
    final m = RegExp(r'应修\s*([\d.]+)\s*/\s*已修\s*([\d.]+)').firstMatch(title);
    if (m == null) return null;
    final req = double.tryParse(m.group(1)!) ?? 0;
    final done = double.tryParse(m.group(2)!) ?? 0;
    if (req <= 0) return null;
    return (done / req).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(jwxtTrainingProgramProvider);
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return asyncData.when(
      loading: () => const AppLoadingState(label: '正在加载培养方案...'),
      error: (err, _) => AppErrorState(
        message: '加载培养方案失败：$err',
        onRetry: () => ref.invalidate(jwxtTrainingProgramProvider),
      ),
      data: (program) {
        if (program.groups.isEmpty && program.objectives.isEmpty) {
          return const AppEmptyState(title: '暂无培养方案内容');
        }
        final q = _query.trim().toLowerCase();

        return RefreshIndicator(
          color: colors.brandPrimary,
          onRefresh: () async => ref.refresh(jwxtTrainingProgramProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: '搜索课程名称、编号或课程性质',
                  border: const OutlineInputBorder(
                    borderRadius: AppRadius.button,
                  ),
                  isDense: true,
                  suffixIcon: q.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: AppSpacing.md),
              if (program.objectives.isNotEmpty && q.isEmpty) ...[
                JwxtSurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      title: Text(
                        '培养目标与说明',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      children: [
                        for (final line in program.objectives)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                line,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              for (final group in program.groups) ...[
                _ProgramGroupCard(
                  group: group,
                  query: q,
                  progress: _extractProgress(group.title),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ProgramGroupCard extends StatelessWidget {
  const _ProgramGroupCard({
    required this.group,
    required this.query,
    required this.progress,
  });

  final JwxtTrainingProgramGroup group;
  final String query;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final courses = query.isEmpty
        ? group.courses
        : group.courses.where((c) {
            return c.courseName.toLowerCase().contains(query) ||
                c.courseCode.toLowerCase().contains(query) ||
                c.courseNature.toLowerCase().contains(query);
          }).toList();

    if (query.isNotEmpty && courses.isEmpty) {
      return const SizedBox.shrink();
    }

    return JwxtSurfaceCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: query.isNotEmpty || group.title.contains('必修'),
          title: Text(
            group.title,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.xs),
              Text(
                '共 ${courses.length} 门${group.summaryCredits.isNotEmpty ? ' · 总计 ${group.summaryCredits} 学分' : ''}',
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              ),
              if (progress != null) ...[
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: AppRadius.card,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: colors.surfaceSubtle,
                    color: colors.brandPrimary,
                  ),
                ),
              ],
            ],
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          children: [
            for (var i = 0; i < courses.length; i++) ...[
              if (i > 0) Divider(height: 1, color: colors.borderSubtle),
              _ProgramCourseRow(course: courses[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProgramCourseRow extends StatelessWidget {
  const _ProgramCourseRow({required this.course});

  final JwxtTrainingProgramCourse course;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final done = course.completionStatus.contains('已修');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  course.courseName,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              JwxtBadge(
                text: course.completionStatus.isEmpty
                    ? '未修'
                    : course.completionStatus,
                accent: done,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${course.courseCode} · ${course.credits} 学分 · ${course.totalHours} 学时'
            '${course.semester.isNotEmpty ? ' · 第${course.semester}学期' : ''}',
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

enum _ExecutionFilter {
  all('', '全部课程'),
  uncompleted('yxwx', '应修未修'),
  failed('yxwjg', '已修未及格');

  const _ExecutionFilter(this.selectValue, this.label);
  final String selectValue;
  final String label;
}

/// 培养计划执行情况 Tab（支持 全部 / 应修未修 / 已修未及格 筛选与搜索）
class JwxtTrainingPlanExecutionTab extends ConsumerStatefulWidget {
  const JwxtTrainingPlanExecutionTab({super.key});

  @override
  ConsumerState<JwxtTrainingPlanExecutionTab> createState() =>
      _JwxtTrainingPlanExecutionTabState();
}

class _JwxtTrainingPlanExecutionTabState
    extends ConsumerState<JwxtTrainingPlanExecutionTab> {
  final _searchController = TextEditingController();
  _ExecutionFilter _filter = _ExecutionFilter.all;
  String _query = '';
  bool _loading = true;
  String? _error;
  List<JwxtTrainingPlanCourse> _courses = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(jwxtGatewayProvider)
          .fetchTrainingPlanExecution(select: _filter.selectValue);
      if (!mounted) return;
      setState(() {
        _courses = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? _courses
        : _courses.where((c) {
            return c.courseName.toLowerCase().contains(q) ||
                c.courseCode.toLowerCase().contains(q) ||
                c.department.toLowerCase().contains(q) ||
                c.semester.toLowerCase().contains(q);
          }).toList();

    return RefreshIndicator(
      color: colors.brandPrimary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _ExecutionFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(f.label),
                      selected: _filter == f,
                      onSelected: (_) {
                        if (_filter == f) return;
                        setState(() => _filter = f);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: '搜索课程名称、编号、学期或开课单位',
              border: const OutlineInputBorder(borderRadius: AppRadius.button),
              isDense: true,
              suffixIcon: q.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_loading && _courses.isEmpty)
            const AppLoadingState(label: '正在加载培养计划执行情况...')
          else if (_error != null && _courses.isEmpty)
            AppErrorState(message: '加载失败：$_error', onRetry: _load)
          else if (visible.isEmpty)
            const AppEmptyState(title: '暂无符合条件的执行计划课程')
          else ...[
            AppSectionHeader(
              title: _filter.label,
              trailing: JwxtBadge(text: '${visible.length} 门', accent: true),
            ),
            for (final c in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: JwxtSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.courseName,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (c.examScore.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.sm),
                            JwxtBadge(text: '成绩 ${c.examScore}', accent: true),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${c.semester} · ${c.courseNature} · ${c.credits} 学分 · ${c.totalHours} 学时',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      if (c.department.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${c.courseCode} · ${c.department}（${c.assessmentMethod}）',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
