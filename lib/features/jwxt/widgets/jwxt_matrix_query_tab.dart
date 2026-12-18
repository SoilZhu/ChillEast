import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/jwxt_provider.dart';
import 'jwxt_cards.dart';

enum JwxtMatrixKind {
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

  const JwxtMatrixKind(this.type, this.label, this.keywordLabel, this.hint);
  final JwxtMatrixQueryType type;
  final String label;
  final String keywordLabel;
  final String hint;
}

/// 班级 / 教师 / 教室 / 课程四合一课表查询 Tab
class JwxtMatrixQueryTab extends ConsumerStatefulWidget {
  const JwxtMatrixQueryTab({super.key});

  @override
  ConsumerState<JwxtMatrixQueryTab> createState() => _JwxtMatrixQueryTabState();
}

class _JwxtMatrixQueryTabState extends ConsumerState<JwxtMatrixQueryTab> {
  final _keywordController = TextEditingController();
  final Map<JwxtMatrixQueryType, JwxtQueryOptions> _optionsCache = {};

  JwxtMatrixKind _kind = JwxtMatrixKind.classRoom;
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

  Future<void> _loadOptionsFor(JwxtMatrixKind kind) async {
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
        final count =
            await gateway.fetchSectionCount(semester: opts.defaultSemester);
        if (count > 0 && mounted) _sectionCount = count;
      }
      if (!mounted) return;
      _applyLoadedOptions(opts);
    } catch (_) {
      // Keep defaults on error.
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _applyLoadedOptions(JwxtQueryOptions opts) {
    setState(() {
      if (opts.defaultSemester.isNotEmpty) _semester = opts.defaultSemester;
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
        if (!list.any((o) => o.value == _majorId)) _majorId = '';
      });
    } catch (_) {}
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
        if (!list.any((o) => o.value == _buildingId)) _buildingId = '';
      });
    } catch (_) {}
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
        case JwxtMatrixKind.classRoom:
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
        case JwxtMatrixKind.teacher:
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
        case JwxtMatrixKind.classroom:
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
        case JwxtMatrixKind.course:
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
          JwxtOption(value: i.toString().padLeft(2, '0'), label: '第$i节'),
      ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final opts = _optionsCache[_kind.type] ?? const JwxtQueryOptions();
    final semesters = opts.semesters.isNotEmpty
        ? opts.semesters
        : [JwxtOption(value: _semester, label: _semester)];

    return ListView(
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
              for (final kind in JwxtMatrixKind.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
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
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        JwxtSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: JwxtOptionDropdown(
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
                        border: const OutlineInputBorder(
                          borderRadius: AppRadius.button,
                        ),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _query(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: AppSpacing.sm),
                  title: Text(
                    _loadingOptions ? '正在加载筛选选项...' : '更多筛选条件',
                    style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                  ),
                  children: _buildExtraFilters(opts),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.brandPrimary,
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.button,
                  ),
                ),
                onPressed: _loading ? null : _query,
                icon: const Icon(Icons.search_rounded),
                label: Text(_loading ? '查询中...' : '查询${_kind.label}'),
              ),
            ],
          ),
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
        else ...[
          AppSectionHeader(
            title: '查询结果',
            trailing: JwxtBadge(text: '${_results!.length} 条', accent: true),
          ),
          for (final item in _results!)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: JwxtCourseCard(
                entry: item,
                showRowLabel: true,
                showDayLabel: true,
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _buildExtraFilters(JwxtQueryOptions opts) {
    return [
      if (opts.departments.isNotEmpty) ...[
        JwxtOptionDropdown(
          label: _kind == JwxtMatrixKind.teacher ? '所属院系' : '上课院系',
          value: _departmentId,
          options: opts.departments,
          onChanged: (v) {
            setState(() => _departmentId = v);
            if (_kind == JwxtMatrixKind.classRoom) _refreshMajors();
          },
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (_kind == JwxtMatrixKind.classRoom) ...[
        Row(
          children: [
            if (opts.grades.isNotEmpty)
              Expanded(
                child: JwxtOptionDropdown(
                  label: '年级',
                  value: _grade,
                  options: opts.grades,
                  onChanged: (v) {
                    setState(() => _grade = v);
                    _refreshMajors();
                  },
                ),
              ),
            if (opts.grades.isNotEmpty) const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: JwxtOptionDropdown(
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
      if (_kind == JwxtMatrixKind.teacher && opts.teacherTitles.isNotEmpty) ...[
        JwxtOptionDropdown(
          label: '教师职称',
          value: _teacherTitle,
          options: opts.teacherTitles,
          onChanged: (v) => setState(() => _teacherTitle = v),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (_kind == JwxtMatrixKind.classroom) ...[
        Row(
          children: [
            if (opts.campuses.isNotEmpty)
              Expanded(
                child: JwxtOptionDropdown(
                  label: '校区',
                  value: _campusId,
                  options: opts.campuses,
                  onChanged: (v) {
                    setState(() => _campusId = v);
                    _refreshBuildings();
                  },
                ),
              ),
            if (opts.campuses.isNotEmpty) const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: JwxtOptionDropdown(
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
      if (_kind == JwxtMatrixKind.course) ...[
        if (opts.offeringDepartments.isNotEmpty) ...[
          JwxtOptionDropdown(
            label: '开课院系',
            value: _offeringDepartmentId,
            options: opts.offeringDepartments,
            onChanged: (v) => setState(() => _offeringDepartmentId = v),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (opts.courseAttributes.isNotEmpty) ...[
          JwxtOptionDropdown(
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
              child: JwxtOptionDropdown(
                label: '起始周',
                value: _weekStart,
                options: opts.weeks,
                onChanged: (v) => setState(() => _weekStart = v),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: JwxtOptionDropdown(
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
              child: JwxtOptionDropdown(
                label: '起始星期',
                value: _weekdayStart,
                options: opts.weekdays,
                onChanged: (v) => setState(() => _weekdayStart = v),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: JwxtOptionDropdown(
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
            child: JwxtOptionDropdown(
              label: '起始节次',
              value: _sectionStart,
              options: _sectionOptions,
              onChanged: (v) => setState(() => _sectionStart = v),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: JwxtOptionDropdown(
              label: '结束节次',
              value: _sectionEnd,
              options: _sectionOptions,
              onChanged: (v) => setState(() => _sectionEnd = v),
            ),
          ),
        ],
      ),
    ];
  }
}
