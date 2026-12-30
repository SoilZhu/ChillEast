import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overridable gateway factory wired in `lib/app/overrides/feature_hook_overrides.dart`
/// so `features/teaching_eval` never imports `core/network/`.
final teachingEvalGatewayProvider = Provider<TeachingEvalGateway>(
  (ref) => throw UnimplementedError(
    'teachingEvalGatewayProvider must be overridden at app startup',
  ),
);

/// Loaded dashboard snapshot for the native teaching evaluation home page.
class TeachingEvalOverview {
  const TeachingEvalOverview({
    required this.tasks,
    required this.selectedTask,
    required this.pendingItems,
    required this.completedItems,
  });

  final List<TeachingEvalTaskSummary> tasks;
  final TeachingEvalTaskSummary? selectedTask;
  final List<TeachingEvalItem> pendingItems;
  final List<TeachingEvalItem> completedItems;

  List<TeachingEvalItem> evaluableItemsAt(DateTime now) =>
      pendingItems.where((e) => e.canEvaluateAt(now)).toList();

  TeachingEvalOverview copyWithItemSubmitted(TeachingEvalItem item) {
    final nextPending =
        pendingItems.where((e) => e.targetKey != item.targetKey).toList();
    final nextCompleted = [
      item.copyWith(isAnswered: true),
      ...completedItems.where((e) => e.targetKey != item.targetKey),
    ];
    final updatedTask = selectedTask == null
        ? null
        : TeachingEvalTaskSummary(
            taskId: selectedTask!.taskId,
            questionnaireId: selectedTask!.questionnaireId,
            questionnaireName: selectedTask!.questionnaireName,
            evaType: selectedTask!.evaType,
            evaTypeName: selectedTask!.evaTypeName,
            ownerCode: selectedTask!.ownerCode,
            ownerName: selectedTask!.ownerName,
            answeredCount: selectedTask!.answeredCount + 1,
            totalAnswerCount: selectedTask!.totalAnswerCount,
            startTime: selectedTask!.startTime,
            endTime: selectedTask!.endTime,
          );
    return TeachingEvalOverview(
      tasks: tasks
          .map((t) =>
              updatedTask != null && t.taskId == updatedTask.taskId
                  ? updatedTask
                  : t)
          .toList(),
      selectedTask: updatedTask,
      pendingItems: nextPending,
      completedItems: nextCompleted,
    );
  }
}

final teachingEvalOverviewProvider =
    AsyncNotifierProvider<TeachingEvalOverviewNotifier, TeachingEvalOverview>(
  TeachingEvalOverviewNotifier.new,
);

class TeachingEvalOverviewNotifier
    extends AsyncNotifier<TeachingEvalOverview> {
  @override
  Future<TeachingEvalOverview> build() => _load();

  Future<TeachingEvalOverview> _load({int? preferredTaskId}) async {
    final gateway = ref.read(teachingEvalGatewayProvider);
    await gateway.authenticate();
    var tasks = await gateway.fetchTaskSummaries(status: 'UnFinished');
    if (tasks.isEmpty) {
      tasks = await gateway.fetchTaskSummaries(status: 'Finished');
    }
    if (tasks.isEmpty) {
      return const TeachingEvalOverview(
        tasks: [],
        selectedTask: null,
        pendingItems: [],
        completedItems: [],
      );
    }

    final selected = preferredTaskId == null
        ? tasks.first
        : tasks.firstWhere(
            (t) => t.taskId == preferredTaskId,
            orElse: () => tasks.first,
          );

    final results = await Future.wait([
      gateway.fetchTaskItems(task: selected, answered: false),
      gateway.fetchTaskItems(task: selected, answered: true),
    ]);

    return TeachingEvalOverview(
      tasks: tasks,
      selectedTask: selected,
      pendingItems: results[0],
      completedItems: results[1],
    );
  }

  Future<void> refresh({int? taskId}) async {
    final previousTaskId = taskId ?? state.valueOrNull?.selectedTask?.taskId;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _load(preferredTaskId: previousTaskId));
  }

  void markSubmitted(TeachingEvalItem item) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWithItemSubmitted(item));
  }
}
