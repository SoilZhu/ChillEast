import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../leave/models/leave_models.dart';
import '../../leave/providers/leave_cache_provider.dart';
import '../../leave/screens/leave_detail_screen.dart';
import '../../leave/screens/leave_list_screen.dart';
import '../controllers/home_split_navigation.dart';
import 'home_section_card.dart';

DateTime? _parseLeaveDate(String str) {
  if (str.isEmpty) return null;
  return DateTime.tryParse(str) ??
      DateTime.tryParse(str.replaceFirst(' ', 'T'));
}

bool _isOngoingLeave(LeaveRecord record, DateTime now) {
  final start = _parseLeaveDate(record.startTime);
  final end = _parseLeaveDate(record.endTime);
  if (start == null || end == null) return false;
  return start.isBefore(now) && end.isAfter(now);
}

bool _isLeaveWithin7Days(LeaveRecord record, DateTime now) {
  final start = _parseLeaveDate(record.startTime);
  final end = _parseLeaveDate(record.endTime);
  if (start == null) return false;

  // 如果当前时间已经过了请假的目标时间（结束时间），则不显示
  if (end != null && !end.isAfter(now)) {
    return false;
  }
  if (end == null && !start.isAfter(now)) {
    return false;
  }

  final sevenDaysLater = now.add(const Duration(days: 7));
  // 7天内即将开始或正在进行中
  return start.isBefore(sevenDaysLater);
}

/// Returns whether a [LeaveRecord] should be shown on the home feed.
bool shouldDisplayHomeLeave(LeaveRecord record, {DateTime? now}) {
  final current = now ?? DateTime.now();
  // 待审核 (0) 和 审核中 (8)：展示 7 天内的
  if (record.auditStatus == '0' ||
      record.auditStatus == '8' ||
      record.auditStatusName == '待审核' ||
      record.auditStatusName == '审核中') {
    return _isLeaveWithin7Days(record, current);
  }
  // 驳回 / 不通过的不在首页展示
  if (record.auditResultName.contains('不通过') ||
      record.auditResultName.contains('驳回') ||
      record.auditResultName.contains('拒绝')) {
    return false;
  }
  // 已通过：保持现在的已通过展示（即进行中的请假）
  return _isOngoingLeave(record, current);
}

/// Displays up to 3 ongoing or upcoming pending leave records on the home feed.
class HomeLeaveSection extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeLeaveSection({
    super.key,
    required this.onNavigate,
  });

  /// Returns true when there is at least one leave record to show on home.
  static bool hasContent(WidgetRef ref) {
    final list = ref.watch(leaveCacheProvider).valueOrNull ?? [];
    return list.any((record) => shouldDisplayHomeLeave(record));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(leaveCacheProvider);
    final leaves = (cachedAsync.valueOrNull ?? [])
        .where((record) => shouldDisplayHomeLeave(record))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (leaves.isEmpty) return const SizedBox.shrink();

    final display = leaves.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.funcLeave,
      onMore: () {
        onNavigate(const LeaveListScreen(), id: 'leave');
      },
      items: display.map((record) {
        final duration = record.getLocalizedDuration(context);
        final title = duration.isNotEmpty
            ? '${record.typeName} · $duration'
            : (record.typeName.isEmpty
                ? context.l10n.leaveApplication
                : record.typeName);
        return HomeSectionItem(
          onTap: () => _openLeaveDetail(context, ref, record),
          child: HomeSectionRow(
            icon: Icons.event_note_outlined,
            iconColor: const Color(0xFF009688),
            title: title,
            time: record.timeRange,
            status: record.getLocalizedStatus(context),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _openLeaveDetail(
    BuildContext context,
    WidgetRef ref,
    LeaveRecord record,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        LeaveDetailScreen(item: record),
        id: 'leave_${record.hashCode}',
      );
      return;
    }
    final changed = await AppNavigator.push<bool>(
      context,
      '/leave_detail',
      extra: record,
      fallbackBuilder: (_) => LeaveDetailScreen(item: record),
    );
    if (changed == true && context.mounted) {
      ref.read(leaveCacheProvider.notifier).refresh();
    }
  }
}
