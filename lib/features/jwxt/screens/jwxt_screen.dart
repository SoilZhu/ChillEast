import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/jwxt_provider.dart';

enum _MatrixQueryKind {
  classRoom(
    JwxtMatrixQueryType.classTimetable,
    '班级课表',
    '班级名称',
    '如：计算机26-1',
  ),
  teacher(
    JwxtMatrixQueryType.teacherTimetable,
    '教师课表',
    '教师姓名',
    '输入教师姓名',
  ),
  classroom(
    JwxtMatrixQueryType.classroomTimetable,
    '教室课表',
    '教室名称',
    '如：七教101',
  ),
  course(
    JwxtMatrixQueryType.courseTimetable,
    '课程课表',
    '课程名称',
    '如：大学物理A2',
  );

  const _MatrixQueryKind(
    this.type,
    this.label,
    this.keywordLabel,
    this.hint,
  );
  final JwxtMatrixQueryType type;
  final String label;
  final String keywordLabel;
  final String hint;
}

/// 强智教务系统原生入口（学期理论课表、课表查询、调课查询、培养方案、计划执行）
class JwxtScreen extends ConsumerWidget {
  const JwxtScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 5,
      child: AppPageScaffold(
        title: '教务系统',
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: '理论课表'),
            Tab(text: '课表查询'),
            Tab(text: '调课查询'),
            Tab(text: '培养方案'),
            Tab(text: '计划执行'),
          ],
        ),
        body: const TabBarView(
          children: [
            _PersonalTimetableTab(),
            _MatrixQueryTab(),
            _AdjustmentsTab(),
            _TrainingProgramTab(),
            _TrainingPlanExecutionTab(),
          ],
        ),
      ),
    );
  }
}

class _PersonalTimetableTab extends ConsumerWidget {
  const _PersonalTimetableTab();

  static const List<String> _dayLabels = [
    '',
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(jwxtPersonalTimetableProvider);
    return asyncData.when(
      loading: () => const AppLoadingState(label: '正在加载学期理论课表...'),
      error: (err, _) => AppErrorState(
        message: '加载课表失败：$err',
        onRetry: () => ref.invalidate(jwxtPersonalTimetableProvider),
      ),
      data: (entries) {
        if (entries.isEmpty) {
          return AppEmptyState(
            title: '暂无理论课表数据',
            subtitle: '可尝试下拉刷新或切换网络代理模式',
            action: FilledButton.tonal(
              onPressed: () => ref.invalidate(jwxtPersonalTimetableProvider),
              child: const Text('重新加载'),
            ),
          );
        }
        final grouped = <int, List<JwxtTimetableCellEntry>>{};
        for (final entry in entries) {
          grouped.putIfAbsent(entry.dayOfWeek, () => []).add(entry);
        }
        final days = grouped.keys.toList()..sort();

        return RefreshIndicator(
          onRefresh: () async =>
              ref.refresh(jwxtPersonalTimetableProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (final day in days) ...[
                AppSectionHeader(
                  title: day >= 1 && day <= 7 ? _dayLabels[day] : '第 $day 天',
                ),
                for (final item in grouped[day]!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _TimetableEntryCard(entry: item),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MatrixQueryTab extends ConsumerStatefulWidget {
  const _MatrixQueryTab();

  @override
  ConsumerState<_MatrixQueryTab> createState() => _MatrixQueryTabState();
}

class _MatrixQueryTabState extends ConsumerState<_MatrixQueryTab> {
  final _keywordController = TextEditingController();
  final Map<JwxtMatrixQueryType, JwxtQueryOptions> _optionsCache = {};

  _MatrixQueryKind _kind = _MatrixQueryKind.classRoom;
  bool _loadingOptions = false;
  bool _loading = false;
  String? _error;
  List<JwxtTimetableCellEntry>? _results;

  String _semester = '2026-2027-1';
  String _departmentId = '';
  String _grade = '';
  String _majorId = '';
  String _teacherTitle = '';
  String _campusId = '';
  String _buildingId = '';
  String _offeringDepartmentId = '';
  String _courseAttribute = '';
  String _weekStart = '';
  String _weekEnd = '';
  String _weekdayStart = '';
  String _weekdayEnd = '';
  String _sectionStart = '';
  String _sectionEnd = '';

  List<JwxtOption> _majors = const [];
  List<JwxtOption> _buildings = const [];
  int _sectionCount = 12;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _loadOptionsFor(_kind));
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _loadOptionsFor(_MatrixQueryKind kind) async {
    final cached = _optionsCache[kind.type];
    if (cached != null) {
      _applyLoadedOptions(cached);
      return;
    }
    setState(() => _loadingOptions = true);
    try {
      final gateway = ref.read(jwxtGatewayProvider);
      final opts = await gateway.fetchMatrixFilterOptions(kind.type);
      _optionsCache[kind.type] = opts;
      if (opts.defaultSemester.isNotEmpty) {
        final count = await gateway.fetchSectionCount(
          semester: opts.defaultSemester,
        );
        if (count > 0 && mounted) {
          _sectionCount = count;
        }
      }
      if (!mounted) return;
      _applyLoadedOptions(opts);
    } catch (_) {
      // Keep default fallback values if option preloading fails.
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _applyLoadedOptions(JwxtQueryOptions opts) {
    setState(() {
      if (opts.defaultSemester.isNotEmpty) {
        _semester = opts.defaultSemester;
      }
      _departmentId = '';
      _grade = '';
      _majorId = '';
      _teacherTitle = '';
      _campusId = '';
      _buildingId = '';
      _offeringDepartmentId = '';
      _courseAttribute = '';
      _majors = const [];
      _buildings = const [];
    });
  }

  Future<void> _refreshMajors() async {
    if (_departmentId.isEmpty) {
      setState(() {
        _majors = const [];
        _majorId = '';
      });
      return;
    }
    try {
      final list = await ref
          .read(jwxtGatewayProvider)
          .fetchMajors(departmentId: _departmentId, grade: _grade);
      if (!mounted) return;
      setState(() {
        _majors = list;
        if (!list.any((o) => o.value == _majorId)) {
          _majorId = '';
        }
      });
    } catch (_) {
      // Ignore cascading fetch errors.
    }
  }

  Future<void> _refreshBuildings() async {
    if (_campusId.isEmpty) {
      setState(() {
        _buildings = const [];
        _buildingId = '';
      });
      return;
    }
    try {
      final list = await ref
          .read(jwxtGatewayProvider)
          .fetchBuildings(campusId: _campusId);
      if (!mounted) return;
      setState(() {
        _buildings = list;
        if (!list.any((o) => o.value == _buildingId)) {
          _buildingId = '';
        }
      });
    } catch (_) {
      // Ignore cascading fetch errors.
    }
  }

  Future<void> _query() async {
    final keyword = _keywordController.text.trim();
    if (_semester.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final gateway = ref.read(jwxtGatewayProvider);
      final List<JwxtTimetableCellEntry> data;
      switch (_kind) {
        case _MatrixQueryKind.classRoom:
          data = await gateway.fetchClassTimetable(
            JwxtClassTimetableFilter(
              semester: _semester,
              departmentId: _departmentId,
              grade: _grade,
              majorId: _majorId,
              className: keyword,
              weekStart: _weekStart,
              weekEnd: _weekEnd,
              weekdayStart: _weekdayStart,
              weekdayEnd: _weekdayEnd,
              sectionStart: _sectionStart,
              sectionEnd: _sectionEnd,
            ),
          );
        case _MatrixQueryKind.teacher:
          data = await gateway.fetchTeacherTimetable(
            JwxtTeacherTimetableFilter(
              semester: _semester,
              departmentId: _departmentId,
              titleCode: _teacherTitle,
              teacherName: keyword,
              weekStart: _weekStart,
              weekEnd: _weekEnd,
              weekdayStart: _weekdayStart,
              weekdayEnd: _weekdayEnd,
              sectionStart: _sectionStart,
              sectionEnd: _sectionEnd,
            ),
          );
        case _MatrixQueryKind.classroom:
          data = await gateway.fetchClassroomTimetable(
            JwxtClassroomTimetableFilter(
              semester: _semester,
              departmentId: _departmentId,
              campusId: _campusId,
              buildingId: _buildingId,
              roomName: keyword,
              weekStart: _weekStart,
              weekEnd: _weekEnd,
              weekdayStart: _weekdayStart,
              weekdayEnd: _weekdayEnd,
              sectionStart: _sectionStart,
              sectionEnd: _sectionEnd,
            ),
          );
        case _MatrixQueryKind.course:
          data = await gateway.fetchCourseTimetable(
            JwxtCourseTimetableFilter(
              semester: _semester,
              departmentId: _departmentId,
              offeringDepartmentId: _offeringDepartmentId,
              courseAttribute: _courseAttribute,
              courseName: keyword,
              weekStart: _weekStart,
              weekEnd: _weekEnd,
              weekdayStart: _weekdayStart,
              weekdayEnd: _weekdayEnd,
              sectionStart: _sectionStart,
              sectionEnd: _sectionEnd,
            ),
          );
      }
      if (!mounted) return;
      setState(() {
        _results = data;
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

  List<JwxtOption> get _sectionOptions => <JwxtOption>[
        const JwxtOption(value: '', label: '不限'),
        for (var i = 1; i <= _sectionCount; i++)
          JwxtOption(
            value: i.toString().padLeft(2, '0'),
            label: '第$i节',
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final opts = _optionsCache[_kind.type] ?? const JwxtQueryOptions();
    final semesters = opts.semesters.isNotEmpty
        ? opts.semesters
        : [JwxtOption(value: _semester, label: _semester)];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final kind in _MatrixQueryKind.values)
              ChoiceChip(
                label: Text(kind.label),
                selected: _kind == kind,
                onSelected: (_) {
                  setState(() {
                    _kind = kind;
                    _results = null;
                    _error = null;
                  });
                  _loadOptionsFor(kind);
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _OptionDropdown(
                label: '学年学期',
                value: semesters.any((s) => s.value == _semester)
                    ? _semester
                    : semesters.first.value,
                options: semesters,
                onChanged: (v) => setState(() => _semester = v),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 3,
              child: TextField(
                controller: _keywordController,
                decoration: InputDecoration(
                  labelText: _kind.keywordLabel,
                  hintText: _kind.hint,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (_) => _query(),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            _loadingOptions ? '正在加载筛选选项...' : '更多筛选条件',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          children: [
            const SizedBox(height: AppSpacing.sm),
            if (opts.departments.isNotEmpty) ...[
              _OptionDropdown(
                label: _kind == _MatrixQueryKind.teacher ? '所属院系' : '上课院系',
                value: _departmentId,
                options: opts.departments,
                onChanged: (v) {
                  setState(() => _departmentId = v);
                  if (_kind == _MatrixQueryKind.classRoom) _refreshMajors();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (_kind == _MatrixQueryKind.classRoom) ...[
              Row(
                children: [
                  if (opts.grades.isNotEmpty)
                    Expanded(
                      child: _OptionDropdown(
                        label: '年级',
                        value: _grade,
                        options: opts.grades,
                        onChanged: (v) {
                          setState(() => _grade = v);
                          _refreshMajors();
                        },
                      ),
                    ),
                  if (opts.grades.isNotEmpty)
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: _OptionDropdown(
                      label: '专业',
                      value: _majorId,
                      options: [
                        const JwxtOption(value: '', label: '-请选择-'),
                        ..._majors,
                      ],
                      onChanged: (v) => setState(() => _majorId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (_kind == _MatrixQueryKind.teacher &&
                opts.teacherTitles.isNotEmpty) ...[
              _OptionDropdown(
                label: '教师职称',
                value: _teacherTitle,
                options: opts.teacherTitles,
                onChanged: (v) => setState(() => _teacherTitle = v),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (_kind == _MatrixQueryKind.classroom) ...[
              Row(
                children: [
                  if (opts.campuses.isNotEmpty)
                    Expanded(
                      child: _OptionDropdown(
                        label: '校区',
                        value: _campusId,
                        options: opts.campuses,
                        onChanged: (v) {
                          setState(() => _campusId = v);
                          _refreshBuildings();
                        },
                      ),
                    ),
                  if (opts.campuses.isNotEmpty)
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _OptionDropdown(
                      label: '教学楼',
                      value: _buildingId,
                      options: [
                        const JwxtOption(value: '', label: '-请选择-'),
                        ..._buildings,
                      ],
                      onChanged: (v) => setState(() => _buildingId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (_kind == _MatrixQueryKind.course) ...[
              if (opts.offeringDepartments.isNotEmpty) ...[
                _OptionDropdown(
                  label: '开课院系',
                  value: _offeringDepartmentId,
                  options: opts.offeringDepartments,
                  onChanged: (v) => setState(() => _offeringDepartmentId = v),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (opts.courseAttributes.isNotEmpty) ...[
                _OptionDropdown(
                  label: '课程属性',
                  value: _courseAttribute,
                  options: opts.courseAttributes,
                  onChanged: (v) => setState(() => _courseAttribute = v),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
            if (opts.weeks.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: _OptionDropdown(
                      label: '起始周',
                      value: _weekStart,
                      options: opts.weeks,
                      onChanged: (v) => setState(() => _weekStart = v),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _OptionDropdown(
                      label: '结束周',
                      value: _weekEnd,
                      options: opts.weeks,
                      onChanged: (v) => setState(() => _weekEnd = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (opts.weekdays.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: _OptionDropdown(
                      label: '起始星期',
                      value: _weekdayStart,
                      options: opts.weekdays,
                      onChanged: (v) => setState(() => _weekdayStart = v),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _OptionDropdown(
                      label: '结束星期',
                      value: _weekdayEnd,
                      options: opts.weekdays,
                      onChanged: (v) => setState(() => _weekdayEnd = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Row(
              children: [
                Expanded(
                  child: _OptionDropdown(
                    label: '起始节次',
                    value: _sectionStart,
                    options: _sectionOptions,
                    onChanged: (v) => setState(() => _sectionStart = v),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _OptionDropdown(
                    label: '结束节次',
                    value: _sectionEnd,
                    options: _sectionOptions,
                    onChanged: (v) => setState(() => _sectionEnd = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          onPressed: _loading ? null : _query,
          icon: const Icon(Icons.search_rounded),
          label: Text(_loading ? '查询中...' : '查询${_kind.label}'),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const AppLoadingState(label: '正在查询课表...')
        else if (_error != null)
          AppErrorState(message: _error!, onRetry: _query)
        else if (_results == null)
          const AppEmptyState(
            icon: Icons.manage_search_rounded,
            title: '选择条件并点击查询',
          )
        else if (_results!.isEmpty)
          const AppEmptyState(title: '未查询到匹配的课表记录')
        else
          for (final item in _results!)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _TimetableEntryCard(entry: item, showRowLabel: true),
            ),
      ],
    );
  }
}

class _OptionDropdown extends StatelessWidget {
  const _OptionDropdown({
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
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        for (final opt in options)
          DropdownMenuItem<String>(
            value: opt.value,
            child: Text(
              opt.label,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

class _AdjustmentsTab extends ConsumerStatefulWidget {
  const _AdjustmentsTab();

  @override
  ConsumerState<_AdjustmentsTab> createState() => _AdjustmentsTabState();
}

class _AdjustmentsTabState extends ConsumerState<_AdjustmentsTab> {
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
    } catch (_) {
      // Fall back to default semester.
    }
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

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            Expanded(
              child: _OptionDropdown(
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
              onPressed: _loading ? null : _load,
              child: const Text('查询'),
            ),
          ],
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
              child: AppCard(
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surfaceSubtle,
                              borderRadius: AppRadius.card,
                            ),
                            child: Text(
                              item.status,
                              style: textTheme.labelSmall,
                            ),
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
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '原：${item.originalTime} ${item.originalLocation}',
                      style: textTheme.bodySmall,
                    ),
                    Text(
                      '新：${item.newTime} ${item.newLocation}',
                      style: textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _TrainingProgramTab extends ConsumerWidget {
  const _TrainingProgramTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(jwxtTrainingProgramProvider);
    final textTheme = Theme.of(context).textTheme;

    return asyncData.when(
      loading: () => const AppLoadingState(label: '正在加载培养方案...'),
      error: (err, _) => AppErrorState(
        message: '加载培养方案失败：$err',
        onRetry: () => ref.invalidate(jwxtTrainingProgramProvider),
      ),
      data: (program) {
        if (program.sections.isEmpty && program.curriculumRows.isEmpty) {
          return const AppEmptyState(title: '暂无培养方案内容');
        }
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (program.sections.isNotEmpty) ...[
              const AppSectionHeader(title: '培养方案说明'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in program.sections)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Text(line, style: textTheme.bodyMedium),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (program.curriculumRows.isNotEmpty) ...[
              const AppSectionHeader(title: '课程体系明细'),
              for (final row in program.curriculumRows)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      row.join(' · '),
                      style: textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _TrainingPlanExecutionTab extends ConsumerWidget {
  const _TrainingPlanExecutionTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(jwxtTrainingPlanExecutionProvider);
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return asyncData.when(
      loading: () => const AppLoadingState(label: '正在加载培养计划执行情况...'),
      error: (err, _) => AppErrorState(
        message: '加载失败：$err',
        onRetry: () => ref.invalidate(jwxtTrainingPlanExecutionProvider),
      ),
      data: (courses) {
        if (courses.isEmpty) {
          return const AppEmptyState(title: '暂无培养计划执行记录');
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: courses.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final c = courses[index];
            return AppCard(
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
                      if (c.examScore.isNotEmpty)
                        Text(
                          '成绩 ${c.examScore}',
                          style: textTheme.labelMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
                      '${c.department}（${c.assessmentMethod}）',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TimetableEntryCard extends StatelessWidget {
  const _TimetableEntryCard({
    required this.entry,
    this.showRowLabel = false,
  });

  final JwxtTimetableCellEntry entry;
  final bool showRowLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final details = <String>[
      if (showRowLabel && entry.rowLabel.isNotEmpty) entry.rowLabel,
      if (entry.sectionSlot.isNotEmpty) entry.sectionSlot,
      if (entry.weeksText.isNotEmpty) entry.weeksText,
      if (entry.teacher.isNotEmpty) entry.teacher,
      if (entry.classroom.isNotEmpty) entry.classroom,
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.courseName,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              details.join(' · '),
              style: textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            ),
          ],
          if (entry.classesText.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              entry.classesText,
              style: textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
