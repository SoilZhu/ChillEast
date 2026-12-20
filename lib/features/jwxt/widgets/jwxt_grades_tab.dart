import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/brand_switch.dart';
import '../providers/jwxt_provider.dart';
import 'jwxt_grade_cards.dart';

/// 强智教务系统成绩查询页（UI 参考现有成绩查询页，保留官方返回顺序与字段）。
class JwxtGradesTab extends ConsumerStatefulWidget {
  const JwxtGradesTab({super.key});

  @override
  ConsumerState<JwxtGradesTab> createState() => _JwxtGradesTabState();
}

class _JwxtGradesTabState extends ConsumerState<JwxtGradesTab> {
  final TextEditingController _courseNameController = TextEditingController();

  bool _initializing = true;
  bool _loading = false;
  bool _showFilters = false;
  String? _error;

  JwxtGradeQueryOptions _options = const JwxtGradeQueryOptions();
  JwxtGradeResult _result = const JwxtGradeResult();

  String _selectedSemester = '';
  String _selectedNature = '';
  String _selectedDisplayMode = 'all';
  bool _showMakeupRetake = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitial);
  }

  @override
  void dispose() {
    _courseNameController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    if (!mounted) return;
    setState(() {
      _initializing = true;
      _loading = true;
      _error = null;
    });
    try {
      final gw = ref.read(jwxtGatewayProvider);
      final opts = await gw.fetchGradeQueryOptions();
      final defaultSemester = opts.defaultSemester.isNotEmpty
          ? opts.defaultSemester
          : opts.semesters
              .firstWhere(
                (o) => o.value.isNotEmpty,
                orElse: () => const JwxtOption(value: '', label: ''),
              )
              .value;

      if (!mounted) return;
      _options = opts;
      _selectedSemester = defaultSemester;
      _selectedDisplayMode = opts.displayModes.isNotEmpty
          ? opts.displayModes.first.value
          : 'all';
      _initializing = false;
      await _fetchGrades();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _fetchGrades() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gw = ref.read(jwxtGatewayProvider);
      final result = await gw.fetchGrades(
        JwxtGradeFilter(
          semester: _selectedSemester,
          courseNature: _selectedNature,
          courseName: _courseNameController.text.trim(),
          displayMode: _selectedDisplayMode,
          showMakeupRetake: _showMakeupRetake,
        ),
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _refresh() async {
    if (_options.semesters.isEmpty) {
      await _loadInitial();
    } else {
      await _fetchGrades();
    }
  }

  bool get _hasActiveExtraFilters =>
      _selectedNature.isNotEmpty ||
      _selectedDisplayMode != 'all' ||
      _courseNameController.text.trim().isNotEmpty ||
      _showMakeupRetake;

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(jwxtRefreshTickProvider, (_, __) => _refresh());
    final colors = context.appColors;

    return Column(
      children: [
        _buildSemesterBar(context, colors),
        if (_showFilters) _buildFilterPanel(context, colors),
        Divider(
          height: 1,
          thickness: 0.5,
          color: colors.borderSubtle,
        ),
        Expanded(child: _buildBody(context, colors)),
      ],
    );
  }

  Widget _buildSemesterBar(BuildContext context, AppSemanticColors colors) {
    final theme = Theme.of(context);
    final semesters = _options.semesters;
    final hasValidSelection =
        semesters.any((o) => o.value == _selectedSemester);

    return Container(
      width: double.infinity,
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Text(
            '当前学期',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          if (_initializing && semesters.isEmpty)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.brandPrimary,
              ),
            )
          else if (semesters.isNotEmpty)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Theme(
                  data: theme.copyWith(
                    focusColor: Colors.transparent,
                    hoverColor: Colors.transparent,
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                  ),
                  child: DropdownButton<String>(
                    value: hasValidSelection
                        ? _selectedSemester
                        : semesters.first.value,
                    underline: const SizedBox(),
                    focusColor: Colors.transparent,
                    isExpanded: true,
                    icon: Icon(
                      Icons.arrow_drop_down_rounded,
                      color: colors.textMuted,
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.brandPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                    items: [
                      for (final opt in semesters)
                        DropdownMenuItem<String>(
                          value: opt.value,
                          child: Text(
                            opt.label.isEmpty ? '全部学期' : opt.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) {
                      if (val == null || val == _selectedSemester) return;
                      setState(() => _selectedSemester = val);
                      _fetchGrades();
                    },
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: '筛选',
            onPressed: () => setState(() => _showFilters = !_showFilters),
            icon: Icon(
              _showFilters ? Icons.filter_list_off_rounded : Icons.tune_rounded,
              color: (_showFilters || _hasActiveExtraFilters)
                  ? colors.brandPrimary
                  : colors.textMuted,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPanel(BuildContext context, AppSemanticColors colors) {
    final theme = Theme.of(context);
    final displayModes = _options.displayModes.isNotEmpty
        ? _options.displayModes
        : const [
            JwxtOption(value: 'all', label: '显示全部成绩'),
            JwxtOption(value: 'max', label: '显示最好成绩'),
            JwxtOption(value: 'normal', label: '显示正考成绩'),
          ];
    final courseNatures = _options.courseNatures;

    return Container(
      width: double.infinity,
      color: colors.surfaceSubtle,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final mode in displayModes)
                ChoiceChip(
                  label: Text(mode.label.replaceFirst('显示', '')),
                  selected: _selectedDisplayMode == mode.value,
                  onSelected: (selected) {
                    if (!selected || _selectedDisplayMode == mode.value) return;
                    setState(() => _selectedDisplayMode = mode.value);
                    _fetchGrades();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (courseNatures.isNotEmpty) ...[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue:
                        courseNatures.any((o) => o.value == _selectedNature)
                            ? _selectedNature
                            : '',
                    isDense: true,
                    decoration: const InputDecoration(
                      labelText: '课程性质',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: AppRadius.card),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                    ),
                    items: [
                      for (final opt in courseNatures)
                        DropdownMenuItem<String>(
                          value: opt.value,
                          child: Text(
                            opt.value.isEmpty ? '全部' : opt.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) {
                      if (val == null || val == _selectedNature) return;
                      setState(() => _selectedNature = val);
                      _fetchGrades();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: TextField(
                  controller: _courseNameController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: '课程名称',
                    isDense: true,
                    border: const OutlineInputBorder(
                      borderRadius: AppRadius.card,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search_rounded, size: 18),
                      onPressed: _fetchGrades,
                    ),
                  ),
                  onSubmitted: (_) => _fetchGrades(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '是否显示补重成绩',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              BrandSwitch(
                value: _showMakeupRetake,
                onChanged: (val) {
                  setState(() => _showMakeupRetake = val);
                  _fetchGrades();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppSemanticColors colors) {
    if (_loading && _result.items.isEmpty && _error == null) {
      return const AppLoadingState();
    }
    if (_error != null && _result.items.isEmpty) {
      return AppErrorState(
        message: _error!,
        onRetry: _refresh,
      );
    }
    if (_result.items.isEmpty) {
      return RefreshIndicator(
        color: colors.brandPrimary,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            AppEmptyState(
              icon: Icons.assignment_turned_in_outlined,
              title: '未查询到成绩数据',
            ),
          ],
        ),
      );
    }

    final summary = _result.summary;
    final itemOffset = summary != null ? 1 : 0;

    return RefreshIndicator(
      color: colors.brandPrimary,
      onRefresh: _refresh,
      child: Stack(
        children: [
          ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            itemCount: _result.items.length + itemOffset,
            itemBuilder: (context, index) {
              if (summary != null && index == 0) {
                return JwxtGradeSummaryCard(summary: summary);
              }
              final item = _result.items[index - itemOffset];
              return JwxtGradeCard(
                item: item,
                showSemester:
                    _selectedSemester.isEmpty && item.semester.isNotEmpty,
              );
            },
          ),
          if (_loading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: colors.brandPrimary,
              ),
            ),
        ],
      ),
    );
  }
}
