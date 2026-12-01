import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/services/webview_session_service.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../homework/models/homework_model.dart';
import '../../homework/providers/homework_provider.dart';
import '../../workspace/screens/webview_detail_screen.dart';
import 'home_section_card.dart';

/// Displays up to 3 most-urgent pending homework items on the home feed.
class HomeHomeworkSection extends ConsumerWidget {
  final void Function(int index) onNavigateToTab;

  const HomeHomeworkSection({
    super.key,
    required this.onNavigateToTab,
  });

  /// Returns true when there is at least one pending homework item.
  static bool hasContent(WidgetRef ref) {
    final list = ref.watch(homeworkProvider).valueOrNull ?? [];
    return list.any((h) => h.status == HomeworkStatus.pending);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeworkAsync = ref.watch(homeworkProvider);
    final pending = homeworkAsync.maybeWhen(
      data: (list) {
        final items =
            list.where((h) => h.status == HomeworkStatus.pending).toList();
        items.sort((a, b) {
          if (a.endTime == null && b.endTime == null) return 0;
          if (a.endTime == null) return 1;
          if (b.endTime == null) return -1;
          return a.endTime!.compareTo(b.endTime!);
        });
        return items;
      },
      orElse: () => <HomeworkModel>[],
    );

    if (pending.isEmpty) return const SizedBox.shrink();

    // 首页最多展示 3 条，其余进作业页看
    final display = pending.take(3).toList();
    final locale = Localizations.localeOf(context).toString();

    return HomeMergedSection(
      title: context.l10n.tabHomework,
      onMore: () => onNavigateToTab(2),
      items: display.map((item) {
        final String deadlineStr = item.endTime != null
            ? '${context.l10n.deadlinePrefix} ${formatMMMdHm(item.endTime!, locale)}'
            : context.l10n.noDeadline;
        final String timeInfo = item.courseName.isNotEmpty
            ? '${item.courseName} · $deadlineStr'
            : deadlineStr;

        return HomeSectionItem(
          onTap: () => _openHomeworkItem(context, ref, item),
          child: HomeSectionRow(
            icon: Icons.assignment_outlined,
            iconColor: const Color(0xFFF39C12),
            title: item.title,
            time: timeInfo,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _openHomeworkItem(
    BuildContext context,
    WidgetRef ref,
    HomeworkModel item,
  ) async {
    if (item.isManual) {
      onNavigateToTab(2);
    } else if (item.dataUrl.isNotEmpty) {
      final auth = ref.read(authStateProvider);
      if (auth.status == AuthStatus.authenticating) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.homeworkLoggingInWait),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      await ref.read(webViewSessionServiceProvider).prepareChaoxingSession();
      if (context.mounted) {
        AppNavigator.push(
          context,
          '/webview',
          extra: {
            'title': context.l10n.homeworkDetail,
            'url': item.dataUrl,
          },
          fallbackBuilder: (_) => WebViewDetailScreen(
            title: context.l10n.homeworkDetail,
            url: item.dataUrl,
          ),
        );
      }
    } else {
      onNavigateToTab(2);
    }
  }
}
