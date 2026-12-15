import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/ai/models/ai_memory_item.dart';
import 'package:ChillEast/core/ai/services/ai_memory_prompt.dart';

AiMemoryItem memory(String content, {String? category, int minute = 0}) {
  final at = DateTime(2026, 1, 1, 0, minute);
  return AiMemoryItem(
    id: content.hashCode.toString(),
    content: content,
    createdAt: at,
    updatedAt: at,
    category: category,
  );
}

void main() {
  group('AiMemoryPromptBuilder', () {
    test('injects at most 5 memories and prioritizes query matches', () {
      final memories = [
        memory('我住在沁苑10栋502', category: '宿舍'),
        memory('我喜欢早上喝豆浆', category: '饮食'),
        memory('我的考试目标是考研', category: '学习'),
        memory('我的课表偏好大字号', category: '界面'),
        memory('我常用图书馆三楼', category: '图书馆'),
        memory('我周末喜欢去东湖散步', category: '日常'),
        memory('我常用公交卡余额提醒', category: '提醒'),
      ];

      final selected = AiMemoryPromptBuilder.selectMemories(
        memories,
        userQuery: '我宿舍住哪里',
      );

      expect(selected.length, lessThanOrEqualTo(AiMemoryPromptBuilder.maxItems));
      expect(selected.first.content, contains('沁苑10栋'));
      expect(
        selected.every(
          (item) => item.content.length <= AiMemoryPromptBuilder.maxCharsPerItem,
        ),
        isTrue,
      );
    });

    test('truncates very long memory content', () {
      final item = memory('很长的记忆' * 100, category: '测试');
      final selected = AiMemoryPromptBuilder.selectMemories([item]);
      expect(selected, hasLength(1));
      expect(
        selected.first.content.length,
        lessThanOrEqualTo(AiMemoryPromptBuilder.maxCharsPerItem),
      );
    });

    test('buildPromptSection returns empty for no memories', () {
      expect(AiMemoryPromptBuilder.buildPromptSection([]), isEmpty);
    });
  });
}
