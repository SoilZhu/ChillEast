import 'dart:async';

import 'package:ChillEast/core/theme/app_tokens.dart';
import 'package:ChillEast/features/deepseek/providers/deepseek_provider.dart';
import 'package:ChillEast/features/deepseek/screens/deepseek_screen.dart';
import 'package:ChillEast/features/home/controllers/home_split_navigation.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDeepSeekGateway implements DeepSeekGateway {
  _FakeDeepSeekGateway({required this.conversations, required this.messages});

  final List<DeepSeekConversation> conversations;
  final List<DeepSeekMessage> messages;

  @override
  Future<List<DeepSeekConversation>> listConversations({
    int limit = 100,
  }) async =>
      conversations;

  @override
  Future<List<DeepSeekMessage>> listMessages({
    required String conversationId,
    int limit = 20,
    String lastId = '',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return messages;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'DeepSeek history load inside HomeResponsiveFeedLayout does not mutate _RenderLayoutBuilder',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const conv = DeepSeekConversation(id: 'c1', name: 'Test Conversation');
      final messages = List.generate(
        12,
        (i) => DeepSeekMessage(
          id: 'm$i',
          conversationId: 'c1',
          query: 'Question $i about Flutter layout',
          answer: '''
# Heading $i

Here is some **bold** text and `inline code`.

- Item 1
- Item 2

```dart
void main() {
  print('hello from message $i');
}
```

| Col A | Col B |
| ----- | ----- |
| 1     | 2     |
''',
          createdAt: 1700000000 + i,
        ),
      );
      final gateway = _FakeDeepSeekGateway(
        conversations: [conv],
        messages: messages,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [deepSeekGatewayProvider.overrideWithValue(gateway)],
          child: MaterialApp(
            theme: ThemeData(extensions: const [AppSemanticColors.light]),
            home: Scaffold(
              body: HomeResponsiveFeedLayout(
                feedWidgets: const [SizedBox(height: 100)],
                embeddedScreen: const DeepSeekScreen(),
                selectedActionId: 'deepseek',
                isTransitioningToRoute: false,
                onStartTransitionToRoute: () {},
                onCompleteTransitionToRoute: () {},
                onClearEmbedded: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byTooltip('历史对话')));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byTooltip('历史对话'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Conversation'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Question 11 about Flutter layout'), findsOneWidget);
    },
  );
}
