import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../questionnaire/models/questionnaire_models.dart';
import '../../questionnaire/providers/questionnaire_cache_provider.dart';
import '../../questionnaire/screens/questionnaire_detail_screen.dart';
import '../../questionnaire/screens/questionnaire_list_screen.dart';
import '../controllers/home_split_navigation.dart';
import 'home_section_card.dart';

/// Displays up to 3 pending unsubmitted questionnaires on the home feed.
class HomeQuestionnaireSection extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeQuestionnaireSection({
    super.key,
    required this.onNavigate,
  });

  /// Returns true when there is at least one pending unsubmitted questionnaire.
  static bool hasContent(WidgetRef ref) {
    final list = ref.watch(questionnaireCacheProvider).valueOrNull ?? [];
    return list.any((q) => !q.isSubmitted && !q.isExpired);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(questionnaireCacheProvider);
    final pending = (cachedAsync.valueOrNull ?? [])
        .where((q) => !q.isSubmitted && !q.isExpired)
        .toList();
    if (pending.isEmpty) return const SizedBox.shrink();

    // 首页最多展示 3 条，其余进问卷页看
    final display = pending.take(3).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return HomeMergedSection(
      title: context.l10n.pendingQuestionnaires,
      onMore: () {
        onNavigate(const QuestionnaireListScreen(), id: 'questionnaire');
      },
      items: display
          .map((item) => HomeSectionItem(
                onTap: () => _openQuestionnaireDetail(context, ref, item),
                child: HomeSectionRow(
                  icon: Icons.assignment_outlined,
                  iconColor: isDark
                      ? const Color(0xFF81C784)
                      : const Color(0xFF2E7D32),
                  title: item.title.isEmpty
                      ? context.l10n.unnamedQuestionnaire
                      : item.title,
                  time: item.timeRange,
                ),
              ))
          .toList(),
    );
  }

  Future<void> _openQuestionnaireDetail(
    BuildContext context,
    WidgetRef ref,
    QuestionnaireItem item,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        QuestionnaireDetailScreen(item: item),
        id: 'questionnaire_${item.hashCode}',
      );
      return;
    }
    final changed = await AppNavigator.push<bool>(
      context,
      '/questionnaire_detail',
      extra: item,
      fallbackBuilder: (_) => QuestionnaireDetailScreen(item: item),
    );
    if (changed == true && context.mounted) {
      ref.read(questionnaireCacheProvider.notifier).refresh();
    }
  }
}
