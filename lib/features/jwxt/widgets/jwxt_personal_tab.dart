import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/jwxt_provider.dart';
import 'jwxt_cards.dart';

/// 学期理论课表 Tab（支持学年学期、周次切换）
class JwxtPersonalTimetableTab extends ConsumerStatefulWidget {
  const JwxtPersonalTimetableTab({super.key});

  @override
  ConsumerState<JwxtPersonalTimetableTab> createState() =>
      _JwxtPersonalTimetableTabState();
}

class _JwxtPersonalTimetableTabState
    extends ConsumerState<JwxtPersonalTimetableTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  JwxtQueryOptions _options = const JwxtQueryOptions();
  String? _semester;
  String _week = '';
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
    super.build(context);
    ref.listen<int>(jwxtRefreshTickProvider, (_, __) => _load());
    final colors = context.appColors;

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
            Row(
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
                if (_options.semesters.isNotEmpty && _options.weeks.isNotEmpty)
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
            const SizedBox(height: AppSpacing.md),
          ],
          if (_loading && _entries.isEmpty)
            const AppLoadingState(label: '正在加载学期理论课表...')
          else if (_error != null && _entries.isEmpty)
            AppErrorState(message: '加载课表失败：$_error', onRetry: _load)
          else if (_entries.isEmpty)
            AppEmptyState(
              title: '暂无理论课表数据',
              subtitle: '点击右上角或下拉可重新拉取最新课表',
              action: FilledButton.tonal(
                onPressed: _load,
                child: const Text('重新加载'),
              ),
            )
          else
            JwxtDayGroupedTimetable(entries: _entries),
        ],
      ),
    );
  }
}
