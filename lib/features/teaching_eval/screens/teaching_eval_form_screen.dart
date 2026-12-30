import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/teaching_eval_provider.dart';
import '../widgets/eval_card.dart';

class TeachingEvalFormScreen extends ConsumerStatefulWidget {
  const TeachingEvalFormScreen({
    super.key,
    required this.task,
    required this.initialItem,
    required this.evaluableQueue,
  });

  final TeachingEvalTaskSummary task;
  final TeachingEvalItem initialItem;
  final List<TeachingEvalItem> evaluableQueue;

  @override
  ConsumerState<TeachingEvalFormScreen> createState() =>
      _TeachingEvalFormScreenState();
}

class _TeachingEvalFormScreenState
    extends ConsumerState<TeachingEvalFormScreen> {
  late TeachingEvalItem _currentItem;
  late List<TeachingEvalItem> _remainingQueue;

  TeachingEvalFormBundle? _bundle;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  late DateTime _startedAt;
  final Map<int, int> _selectedOptionByQuestion = {};
  final Map<int, TextEditingController> _textControllers = {};
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentItem = widget.initialItem;
    _remainingQueue = widget.evaluableQueue
        .where((e) => e.targetKey != widget.initialItem.targetKey)
        .toList();
    _loadCurrent();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCurrent() async {
    setState(() {
      _loading = true;
      _error = null;
      _bundle = null;
      _selectedOptionByQuestion.clear();
      _reasonController.clear();
      for (final c in _textControllers.values) {
        c.dispose();
      }
      _textControllers.clear();
      _startedAt = DateTime.now();
    });

    try {
      final bundle = await ref.read(teachingEvalGatewayProvider).fetchFormBundle(
            task: widget.task,
            item: _currentItem,
          );
      if (!mounted) return;
      for (final q in bundle.questionnaire.questions) {
        if (q.isOpenText) {
          _textControllers[q.id] = TextEditingController();
        }
      }
      setState(() {
        _bundle = bundle;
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

  List<TeachingEvalQuestion> get _choiceQuestions =>
      _bundle?.questionnaire.questions
          .where((q) => q.isSingleChoice)
          .toList() ??
      const [];

  double get _currentTotalScore {
    var total = 0.0;
    for (final q in _choiceQuestions) {
      final selectedId = _selectedOptionByQuestion[q.id];
      if (selectedId == null) continue;
      for (final opt in q.options) {
        if (opt.id == selectedId) {
          total += opt.bandScore;
          break;
        }
      }
    }
    return total;
  }

  int get _answeredChoiceCount => _choiceQuestions
      .where((q) => _selectedOptionByQuestion.containsKey(q.id))
      .length;

  bool get _allChoicesAnswered =>
      _choiceQuestions.isNotEmpty &&
      _answeredChoiceCount == _choiceQuestions.length;

  bool get _requiresReason {
    final rule = _bundle?.header.reasonSetting;
    if (rule == null || !_allChoicesAnswered) return false;
    return rule.requiresReason(_currentTotalScore);
  }

  void _applyPresetBySortNumber(int sortNumber) {
    HapticFeedback.selectionClick();
    setState(() {
      for (final q in _choiceQuestions) {
        if (q.options.isEmpty) continue;
        final match = q.options.firstWhere(
          (o) => o.sortNumber == sortNumber,
          orElse: () => q.options.first,
        );
        _selectedOptionByQuestion[q.id] = match.id;
      }
    });
  }

  void _appendTag(int questionId, String tag) {
    final controller = _textControllers[questionId];
    if (controller == null) return;
    final current = controller.text.trim();
    if (current.contains(tag)) return;
    final next = current.isEmpty ? tag : '$current；$tag';
    controller
      ..text = next
      ..selection = TextSelection.collapsed(offset: next.length);
  }

  void _openWebFallback() {
    context.push(
      '/webview',
      extra: {
        'title': context.l10n.funcTeachingEval,
        'url': AppConstants.teachingEvalUrl,
        'showAppBar': true,
        'showWebBack': true,
      },
    );
  }

  Future<void> _submit() async {
    final bundle = _bundle;
    if (bundle == null || _submitting) return;
    final l10n = context.l10n;

    for (final q in bundle.questionnaire.questions) {
      if (q.isSingleChoice &&
          !q.isAllowNull &&
          !_selectedOptionByQuestion.containsKey(q.id)) {
        _showSnack(l10n.teachingEvalIncompleteChoice);
        return;
      }
      if (q.isOpenText && !q.isAllowNull) {
        final text = _textControllers[q.id]?.text.trim() ?? '';
        if (text.length < q.minTextNumber) {
          _showSnack(l10n.teachingEvalIncompleteText(q.minTextNumber));
          return;
        }
      }
    }

    if (_requiresReason && _reasonController.text.trim().isEmpty) {
      _showSnack(l10n.teachingEvalReasonRequired);
      return;
    }

    final colors = context.appColors;
    final choice = await showDialog<_SubmitChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.teachingEvalSubmitConfirmTitle),
        content: Text(
          bundle.header.submitConfirmText.isNotEmpty
              ? bundle.header.submitConfirmText
              : l10n.teachingEvalSubmitConfirmFallback,
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.danger),
            onPressed: () => Navigator.of(ctx).pop(_SubmitChoice.cancel),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(_SubmitChoice.submitOnly),
            child: Text(l10n.teachingEvalSubmitAction),
          ),
          if (_remainingQueue.isNotEmpty)
            FilledButton(
              style: FilledButton.styleFrom(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.button,
                ),
              ),
              onPressed: () =>
                  Navigator.of(ctx).pop(_SubmitChoice.submitAndNext),
              child: Text(l10n.teachingEvalSubmitAndNext),
            ),
        ],
      ),
    );
    if (choice == null || choice == _SubmitChoice.cancel || !mounted) return;
    final goNext = choice == _SubmitChoice.submitAndNext;

    setState(() => _submitting = true);
    try {
      final subjects = <TeachingEvalSubjectAnswer>[];
      for (final q in bundle.questionnaire.questions) {
        if (q.isSingleChoice) {
          final optionId = _selectedOptionByQuestion[q.id];
          if (optionId != null) {
            subjects.add(
              TeachingEvalSubjectAnswer(subjectId: q.id, optionId: optionId),
            );
          }
        } else if (q.isOpenText) {
          final optId = q.options.isNotEmpty ? q.options.first.id : 1;
          final text = _textControllers[q.id]?.text.trim() ?? '';
          subjects.add(
            TeachingEvalSubjectAnswer(
              subjectId: q.id,
              optionId: optId,
              itemValue: text,
            ),
          );
        }
      }

      final submitItem = bundle.resolvedDetailId > 0
          ? _currentItem.copyWith(detailId: bundle.resolvedDetailId)
          : _currentItem;
      final elapsed =
          DateTime.now().difference(_startedAt).inSeconds.clamp(1, 3600);
      await ref.read(teachingEvalGatewayProvider).submitAnswer(
            item: submitItem,
            version: bundle.questionnaire.version,
            totalAnsweredSeconds: elapsed,
            subjects: subjects,
            evaluateReason: _requiresReason ? _reasonController.text.trim() : null,
          );

      ref.read(teachingEvalOverviewProvider.notifier).markSubmitted(submitItem);
      if (!mounted) return;

      if (goNext && _remainingQueue.isNotEmpty) {
        final next = _remainingQueue.removeAt(0);
        _showSnack(l10n.teachingEvalSubmittedNext(next.courseName));
        _currentItem = next;
        setState(() => _submitting = false);
        await _loadCurrent();
      } else {
        _showSnack(l10n.teachingEvalSubmittedAllDone);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(e.toString());
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return AppPageScaffold(
      title: _currentItem.courseName,
      actions: [
        IconButton(
          tooltip: l10n.teachingEvalOpenWeb,
          icon: const Icon(Icons.open_in_browser_outlined),
          onPressed: _openWebFallback,
        ),
      ],
      body: _loading
          ? const AppLoadingState()
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _loadCurrent)
              : _bundle == null
                  ? const AppLoadingState()
                  : _buildFormBody(context, _bundle!, colors, textTheme),
    );
  }

  Widget _buildFormBody(
    BuildContext context,
    TeachingEvalFormBundle bundle,
    AppSemanticColors colors,
    TextTheme textTheme,
  ) {
    final l10n = context.l10n;
    if (bundle.questionnaire.hasUnsupportedQuestions) {
      return AppEmptyState(
        icon: Icons.web_outlined,
        title: l10n.teachingEvalUnsupportedType,
        action: FilledButton.icon(
          onPressed: _openWebFallback,
          icon: const Icon(Icons.open_in_browser_outlined),
          label: Text(l10n.teachingEvalOpenWeb),
        ),
      );
    }

    final presetOptions = _choiceQuestions.isNotEmpty
        ? _choiceQuestions.first.options
        : const <TeachingEvalOption>[];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // Quick fill preset bar (user still reviews & confirms submit)
        if (presetOptions.isNotEmpty) ...[
          AppSectionHeader(title: l10n.teachingEvalPresetTitle),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final opt in presetOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ActionChip(
                      label: Text(opt.title),
                      onPressed: () =>
                          _applyPresetBySortNumber(opt.sortNumber),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Questions (1-based display numbering)
        for (var i = 0; i < bundle.questionnaire.questions.length; i++) ...[
          if (bundle.questionnaire.questions[i].isSingleChoice)
            _ChoiceQuestionCard(
              displayIndex: i + 1,
              question: bundle.questionnaire.questions[i],
              selectedOptionId:
                  _selectedOptionByQuestion[bundle.questionnaire.questions[i].id],
              onSelect: (optId) {
                HapticFeedback.selectionClick();
                setState(() => _selectedOptionByQuestion[
                    bundle.questionnaire.questions[i].id] = optId);
              },
            )
          else if (bundle.questionnaire.questions[i].isOpenText)
            _OpenTextQuestionCard(
              displayIndex: i + 1,
              question: bundle.questionnaire.questions[i],
              controller:
                  _textControllers[bundle.questionnaire.questions[i].id]!,
              tagGroups: bundle.tagGroups,
              onTapTag: (tag) =>
                  _appendTag(bundle.questionnaire.questions[i].id, tag),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Conditional evaluation reason when score triggers ReasonSetting
        if (_requiresReason) ...[
          EvalCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.teachingEvalReasonTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.teachingEvalReasonHint,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _reasonController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.teachingEvalReasonPlaceholder,
                    border: const OutlineInputBorder(
                      borderRadius: AppRadius.card,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // Submit button placed at bottom of form, auto-sized, right-aligned
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadius.button,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
            ),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: AppSpacing.lg,
                    height: AppSpacing.lg,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.teachingEvalSubmitAction),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

enum _SubmitChoice { cancel, submitOnly, submitAndNext }

class _ChoiceQuestionCard extends StatelessWidget {
  const _ChoiceQuestionCard({
    required this.displayIndex,
    required this.question,
    required this.selectedOptionId,
    required this.onSelect,
  });

  final int displayIndex;
  final TeachingEvalQuestion question;
  final int? selectedOptionId;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return EvalCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$displayIndex. ${question.title}',
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final opt in question.options)
                ChoiceChip(
                  label: Text(opt.title),
                  selected: selectedOptionId == opt.id,
                  selectedColor: colors.brandPrimary.withValues(alpha: 0.18),
                  onSelected: (_) => onSelect(opt.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OpenTextQuestionCard extends StatelessWidget {
  const _OpenTextQuestionCard({
    required this.displayIndex,
    required this.question,
    required this.controller,
    required this.tagGroups,
    required this.onTapTag,
  });

  final int displayIndex;
  final TeachingEvalQuestion question;
  final TextEditingController controller;
  final List<TeachingEvalTagGroup> tagGroups;
  final ValueChanged<String> onTapTag;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return EvalCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$displayIndex. ${question.title}',
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: controller,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: l10n.teachingEvalSuggestionPlaceholder,
              border: const OutlineInputBorder(borderRadius: AppRadius.card),
            ),
          ),
          if (tagGroups.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            for (final group in tagGroups) ...[
              Text(
                group.subTypeName,
                style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (question.hasPositiveTag)
                    for (final tag in group.positiveTags)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(tag),
                        backgroundColor: colors.success.withValues(alpha: 0.10),
                        onPressed: () => onTapTag(tag),
                      ),
                  if (question.hasNegativeTag)
                    for (final tag in group.negativeTags)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(tag),
                        backgroundColor: colors.warning.withValues(alpha: 0.10),
                        onPressed: () => onTapTag(tag),
                      ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ],
      ),
    );
  }
}
