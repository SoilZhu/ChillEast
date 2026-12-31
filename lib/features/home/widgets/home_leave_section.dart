import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
import 'home_section_card.dart';

DateTime? _parseLeaveDate(String str) {
  if (str.isEmpty) return null;
  return DateTime.tryParse(str) ??
      DateTime.tryParse(str.replaceFirst(' ', 'T'));
}

bool _isOngoingLeave(HomeLeaveItem record, DateTime now) {
  final start = _parseLeaveDate(record.startTime);
  final end = _parseLeaveDate(record.endTime);
  if (start == null || end == null) return false;
  return start.isBefore(now) && end.isAfter(now);
}

bool _isLeaveWithin7Days(HomeLeaveItem record, DateTime now) {
  final start = _parseLeaveDate(record.startTime);
  final end = _parseLeaveDate(record.endTime);
  if (start == null) return false;

  if (end != null && !end.isAfter(now)) {
    return false;
  }
  if (end == null && !start.isAfter(now)) {
    return false;
  }

  final sevenDaysLater = now.add(const Duration(days: 7));
  return start.isBefore(sevenDaysLater);
}

/// Returns whether a [HomeLeaveItem] should be shown on the home feed.
bool shouldDisplayHomeLeave(HomeLeaveItem record, {DateTime? now}) {
  final current = now ?? DateTime.now();
  if (record.auditStatus == '0' ||
      record.auditStatus == '8' ||
      record.auditStatusName == '待审核' ||
      record.auditStatusName == '审核中') {
    return _isLeaveWithin7Days(record, current);
  }
  if (record.auditResultName.contains('不通过') ||
      record.auditResultName.contains('驳回') ||
      record.auditResultName.contains('拒绝')) {
    return false;
  }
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
    final list = ref.watch(homeLeavesProvider).valueOrNull ?? [];
    return list.any((record) => shouldDisplayHomeLeave(record));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(homeLeavesProvider);
    final leaves = (cachedAsync.valueOrNull ?? [])
        .where((record) => shouldDisplayHomeLeave(record))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (leaves.isEmpty) return const SizedBox.shrink();

    final display = leaves.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.funcLeave,
      icon: Icons.event_note_outlined,
      iconColor: context.appColors.textMuted,
      onMore: () {
        onNavigate('/leave', id: 'leave');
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
    HomeLeaveItem record,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        '/leave_detail',
        extra: record.rawPayload,
        id: 'leave_detail_${record.id}',
      );
      return;
    }
    final changed = await context.push<bool>(
      '/leave_detail',
      extra: record.rawPayload,
    );
    if (changed == true) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }
}
