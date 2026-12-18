import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/jwxt_provider.dart';
import 'jwxt_cards.dart';

/// 学期理论课表 Tab（支持学年学期、周次切换与星期筛选）
class JwxtPersonalTimetableTab extends ConsumerStatefulWidget {
  const JwxtPersonalTimetableTab({super.key});

  @override
  ConsumerState<JwxtPersonalTimetableTab> createState() =>
      _JwxtPersonalTimetableTabState();
}

class _JwxtPersonalTimetableTabState
    extends ConsumerState<JwxtPersonalTimetableTab> {
  static const List<({int day, String label})> _dayFilters = [
    (day: -1, label: '全部'),
    (day: 1, label: '星期一'),
    (day: 2, label: '星期二'),
    (day: 3, label: '星期三'),
    (day: 4, label: '星期四'),
    (day: 5, label: '星期五'),
    (day: 6, label: '星期六'),
    (day: 7, label: '星期日'),
    (day: 0, label: '无课表'),
  ];

  JwxtQueryOptions _options = const JwxtQueryOptions();
  String? _semester;
  String _week = '';
  int _selectedDay = -1;
  bool _loading = true;
  String? _error;
  List<JwxtTimetableCellEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_initAndLoad);
  }

  Future<void> _initAndLoad() async {
    try {
      final opts =
          await ref.read(jwxtGatewayProvider).fetchPersonalTimetableOptions();
      if (mounted) {
        setState(() {
          _options = opts;
          if (opts.defaultSemester.isNotEmpty) {
            _semester = opts.defaultSemester;
          }
        });
      }
    } catch (_) {
      // Proceed with direct timetable fetch if options fail.
    }
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(jwxtGatewayProvider).fetchPersonalTimetable(
            semester: _semester,
            week: _week.isEmpty ? null : _week,
          );
      if (!mounted) return;
      setState(() {
        _entries = list;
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

    final filtered = _selectedDay == -1
        ? _entries
        : _entries.where((e) => e.dayOfWeek == _selectedDay).toList();

    final grouped = <int, List<JwxtTimetableCellEntry>>{};
    for (final entry in filtered) {
      grouped.putIfAbsent(entry.dayOfWeek, () => []).add(entry);
    }
    final days = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 0) return 1;
        if (b == 0) return -1;
        return a.compareTo(b);
      });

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
          if (_options.semesters.isNotEmpty || _options.weeks.isNotEmpty) ...[
            JwxtSurfaceCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  if (_options.semesters.isNotEmpty)
                    Expanded(
                      flex: 3,
                      child: JwxtOptionDropdown(
                        label: '学年学期',
                        value: _semester ?? _options.semesters.first.value,
                        options: _options.semesters,
                        onChanged: (v) {
                          setState(() => _semester = v);
                          _load();
                        },
                      ),
                    ),
                  if (_options.semesters.isNotEmpty &&
                      _options.weeks.isNotEmpty)
                    const SizedBox(width: AppSpacing.sm),
                  if (_options.weeks.isNotEmpty)
                    Expanded(
                      flex: 2,
                      child: JwxtOptionDropdown(
                        label: '周次',
                        value: _week,
                        options: _options.weeks,
                        onChanged: (v) {
                          setState(() => _week = v);
                          _load();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in _dayFilters)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(item.label),
                      selected: _selectedDay == item.day,
                      onSelected: (_) =>
                          setState(() => _selectedDay = item.day),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_loading && _entries.isEmpty)
            const AppLoadingState(label: '正在加载学期理论课表...')
          else if (_error != null && _entries.isEmpty)
            AppErrorState(message: '加载课表失败：$_error', onRetry: _load)
          else if (filtered.isEmpty)
            AppEmptyState(
              title: _selectedDay == -1
                  ? '暂无理论课表数据'
                  : '${_dayFilters.firstWhere((f) => f.day == _selectedDay).label}无排课',
              subtitle: '点击右上角或下拉可重新拉取最新课表',
              action: FilledButton.tonal(
                onPressed: _load,
                child: const Text('重新加载'),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                '共 ${filtered.length} 条课程（点击卡片可查看完整详情）',
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              ),
            ),
            for (final day in days) ...[
              AppSectionHeader(
                title: day == 0
                    ? '无课表课程'
                    : _dayFilters
                        .firstWhere(
                          (f) => f.day == day,
                          orElse: () => (day: day, label: '第 $day 天'),
                        )
                        .label,
                trailing: JwxtBadge(
                  text: day == 0
                      ? '${grouped[day]!.length} 门'
                      : '${grouped[day]!.length} 节',
                ),
              ),
              for (final item in grouped[day]!)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: JwxtCourseCard(entry: item),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
