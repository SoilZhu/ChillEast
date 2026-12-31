import 'package:ChillEast/core/theme/app_theme.dart';
import 'package:ChillEast/features/teaching_eval/providers/teaching_eval_provider.dart';
import 'package:ChillEast/features/teaching_eval/screens/teaching_eval_form_screen.dart';
import 'package:ChillEast/features/teaching_eval/screens/teaching_eval_home_screen.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTeachingEvalGateway implements TeachingEvalGateway {
  final List<int> submittedDetailIds = [];

  final _task = const TeachingEvalTaskSummary(
    taskId: 4,
    questionnaireId: 16,
    questionnaireName: '期末学生评价',
    evaType: 'Final',
    evaTypeName: '期末评价',
    ownerCode: '0000',
    ownerName: '教务处',
    answeredCount: 0,
    totalAnswerCount: 2,
  );

  late final _items = [
    TeachingEvalItem(
      detailId: 101,
      questionnaireId: 16,
      questionnaireName: '期末学生评价',
      evaType: 'Final',
      semester: '2026-2027-1',
      courseCode: 'C1',
      courseName: '高等数学',
      classCode: 'CL1',
      className: '一班',
      classNo: '01',
      teacherCode: 'T1',
      teacherName: '张老师',
      personCode: '000000000001',
      status: 0,
      isAnswered: false,
      startTime: DateTime(2026, 1, 1),
      endTime: DateTime(2028, 1, 1),
    ),
    TeachingEvalItem(
      detailId: 102,
      questionnaireId: 16,
      questionnaireName: '期末学生评价',
      evaType: 'Final',
      semester: '2026-2027-1',
      courseCode: 'C2',
      courseName: '大学英语',
      classCode: 'CL2',
      className: '二班',
      classNo: '02',
      teacherCode: 'T2',
      teacherName: '李老师',
      personCode: '000000000001',
      status: 0,
      isAnswered: false,
      startTime: DateTime(2026, 1, 1),
      endTime: DateTime(2028, 1, 1),
    ),
  ];

  @override
  Future<TeachingEvalSession> authenticate({String? oauthAuthorizeUrl}) async =>
      const TeachingEvalSession(
        token: 'fake-token',
        userCode: '000000000001',
        userName: '测试学生',
        universityCode: '10537',
        currentSemester: '2026-2027-1',
      );

  @override
  Future<List<TeachingEvalTaskSummary>> fetchTaskSummaries({
    String? semester,
    String status = 'UnFinished',
  }) async =>
      [_task];

  @override
  Future<List<TeachingEvalItem>> fetchTaskItems({
    required TeachingEvalTaskSummary task,
    required bool answered,
    int pageSize = 100,
  }) async =>
      answered
          ? _items.where((e) => submittedDetailIds.contains(e.detailId)).toList()
          : _items
              .where((e) => !submittedDetailIds.contains(e.detailId))
              .toList();

  @override
  Future<TeachingEvalFormBundle> fetchFormBundle({
    required TeachingEvalTaskSummary task,
    required TeachingEvalItem item,
  }) async =>
      const TeachingEvalFormBundle(
        header: TeachingEvalHeader(
          questionnaireId: 16,
          name: '期末学生评价',
          version: 2,
          maxScore: 100,
          isScore: true,
          hasEnterConfirmText: false,
          enterConfirmText: '',
          enterConfirmDuration: 0,
          hasSubmitConfirmText: true,
          submitConfirmText: '确认提交？',
          submitConfirmDuration: 0,
          reasonSetting: TeachingEvalReasonSetting(
            minScore: 4,
            minInclude: true,
            maxScore: 5,
            maxInclude: true,
            maxTxtNum: 15,
            isSetTxtNum: false,
          ),
        ),
        questionnaire: TeachingEvalQuestionnaire(
          id: 16,
          name: '期末学生评价',
          version: 2,
          isScore: true,
          questions: [
            TeachingEvalQuestion(
              id: 1,
              sortNumber: 1,
              title: '认真负责',
              subjectType: 1,
              score: 5,
              isAllowNull: false,
              minTextNumber: 1,
              hasPositiveTag: false,
              hasNegativeTag: false,
              options: [
                TeachingEvalOption(
                  id: 1,
                  title: '非常同意',
                  bandScore: 5,
                  sortNumber: 1,
                ),
                TeachingEvalOption(
                  id: 2,
                  title: '同意',
                  bandScore: 4.25,
                  sortNumber: 2,
                ),
              ],
            ),
            TeachingEvalQuestion(
              id: 2,
              sortNumber: 2,
              title: '建议',
              subjectType: 4,
              score: 0,
              isAllowNull: true,
              minTextNumber: 0,
              hasPositiveTag: true,
              hasNegativeTag: false,
              options: [
                TeachingEvalOption(
                  id: 1,
                  title: '选项一',
                  bandScore: 0,
                  sortNumber: 1,
                ),
              ],
            ),
          ],
        ),
        tagGroups: [
          TeachingEvalTagGroup(
            subTypeName: '教师教学',
            subTypeSort: 1,
            positiveTags: ['讲解清晰'],
            negativeTags: [],
          ),
        ],
      );

  @override
  Future<TeachingEvalQuestionnaire> fetchSubmittedAnswer({
    required TeachingEvalItem item,
    int? taskId,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> submitAnswer({
    required TeachingEvalItem item,
    required int version,
    required int totalAnsweredSeconds,
    required List<TeachingEvalSubjectAnswer> subjects,
    String? evaluateReason,
  }) async {
    submittedDetailIds.add(item.detailId);
  }
}

void main() {
  testWidgets('TeachingEvalHomeScreen lists open courses', (tester) async {
    final gateway = _FakeTeachingEvalGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [teachingEvalGatewayProvider.overrideWithValue(gateway)],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TeachingEvalHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text('大学英语'), findsOneWidget);
    expect(find.text('可评价'), findsNothing);
  });

  testWidgets('Preset tier fills rating and shows reason field when triggered',
      (tester) async {
    final gateway = _FakeTeachingEvalGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [teachingEvalGatewayProvider.overrideWithValue(gateway)],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TeachingEvalFormScreen(
            task: gateway._task,
            initialItem: gateway._items.first,
            evaluableQueue: gateway._items,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap preset tier "同意" (4.25 falls into [4, 5] ReasonSetting range).
    await tester.tap(find.widgetWithText(ActionChip, '同意'));
    await tester.pumpAndSettle();

    expect(find.text('快捷填写'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('评价理由'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('评价理由'), findsOneWidget);
  });
}
