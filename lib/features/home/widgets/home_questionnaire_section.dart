import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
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
    final list = ref.watch(homeQuestionnairesProvider).valueOrNull ?? [];
    return list.any((q) => !q.isSubmitted && !q.isExpired);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(homeQuestionnairesProvider);
    final pending = (cachedAsync.valueOrNull ?? [])
        .where((q) => !q.isSubmitted && !q.isExpired)
        .toList();
    if (pending.isEmpty) return const SizedBox.shrink();

    final display = pending.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.pendingQuestionnaires,
      icon: Icons.assignment_outlined,
      iconColor: context.appColors.textMuted,
      onMore: () {
        onNavigate('/questionnaire', id: 'questionnaire');
      },
      items: display
          .map((item) => HomeSectionItem(
                onTap: () => _openQuestionnaireDetail(context, ref, item),
                child: HomeSectionRow(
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
    HomeQuestionnaireItem item,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        '/questionnaire_detail',
        extra: item.rawPayload,
        id: 'questionnaire_${item.id}',
      );
      return;
    }
    final changed = await context.push<bool>(
      '/questionnaire_detail',
      extra: item.rawPayload,
    );
    if (changed == true && context.mounted) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }
}
