import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/teaching_eval_provider.dart';
import '../widgets/eval_card.dart';

class TeachingEvalDetailScreen extends ConsumerStatefulWidget {
  const TeachingEvalDetailScreen({
    super.key,
    required this.task,
    required this.item,
  });

  final TeachingEvalTaskSummary task;
  final TeachingEvalItem item;

  @override
  ConsumerState<TeachingEvalDetailScreen> createState() =>
      _TeachingEvalDetailScreenState();
}

class _TeachingEvalDetailScreenState
    extends ConsumerState<TeachingEvalDetailScreen> {
  TeachingEvalQuestionnaire? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(teachingEvalGatewayProvider)
          .fetchSubmittedAnswer(
            item: widget.item,
            taskId: widget.task.taskId,
          );
      if (!mounted) return;
      setState(() {
        _detail = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return AppPageScaffold(
      title: widget.item.courseName,
      body: _loading
          ? const AppLoadingState()
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _load)
              : _detail == null
                  ? const AppLoadingState()
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        if (_detail!.evaluateReason.isNotEmpty) ...[
                          EvalCard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.teachingEvalReasonTitle,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(_detail!.evaluateReason),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        for (var i = 0; i < _detail!.questions.length; i++) ...[
                          _SubmittedQuestionCard(
                            displayIndex: i + 1,
                            question: _detail!.questions[i],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      ],
                    ),
    );
  }
}

class _SubmittedQuestionCard extends StatelessWidget {
  const _SubmittedQuestionCard({
    required this.displayIndex,
    required this.question,
  });

  final int displayIndex;
  final TeachingEvalQuestion question;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    String answerText = '';
    if (question.selectedAnswers.isNotEmpty) {
      final ans = question.selectedAnswers.first;
      if (question.isOpenText) {
        answerText = ans.itemValue;
      } else {
        final matched = question.options.where((o) => o.id == ans.optionId);
        if (matched.isNotEmpty) {
          answerText = '${matched.first.title} (${ans.itemScore})';
        } else {
          answerText = '${ans.itemScore}';
        }
      }
    }

    return EvalCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$displayIndex. ${question.title}',
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            answerText,
            style: textTheme.bodySmall?.copyWith(color: colors.brandPrimary),
          ),
        ],
      ),
    );
  }
}
