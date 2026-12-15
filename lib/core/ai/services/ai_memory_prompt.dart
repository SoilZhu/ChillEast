import '../models/ai_memory_item.dart';

/// 长期记忆注入预算与轻量检索。
///
/// 只把与当前用户问题最相关的一小部分记忆放入 system prompt，
/// 其余记忆仍可通过 `query_memories` 工具按需查询。
class AiMemoryPromptBuilder {
  AiMemoryPromptBuilder._();

  static const int maxItems = 5;
  static const int maxCharsPerItem = 120;
  static const int maxTotalChars = 480;

  /// 按相关性排序；没有查询词时按最近更新排序。
  static List<AiMemoryItem> rankMemories(
    List<AiMemoryItem> memories, {
    String? userQuery,
  }) {
    final query = (userQuery ?? '').trim().toLowerCase();
    final tokens = _tokens(query);

    int score(AiMemoryItem item) {
      if (query.isEmpty) return 0;
      final content = item.content.toLowerCase();
      final category = (item.category ?? '').toLowerCase();
      var value = 0;
      if (content.contains(query)) value += 10;
      if (category.contains(query)) value += 4;
      for (final token in tokens) {
        if (content.contains(token)) value += 2;
        if (category.contains(token)) value += 1;
      }
      return value;
    }

    final ranked = List<AiMemoryItem>.from(memories);
    ranked.sort((a, b) {
      final scoreCompare = score(b).compareTo(score(a));
      if (scoreCompare != 0) return scoreCompare;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return ranked;
  }

  /// 选出预算内的记忆，并把单条内容截断到预算。
  static List<AiMemoryItem> selectMemories(
    List<AiMemoryItem> memories, {
    String? userQuery,
  }) {
    final ranked = rankMemories(memories, userQuery: userQuery);
    final selected = <AiMemoryItem>[];
    var total = 0;

    for (final item in ranked) {
      if (selected.length >= maxItems) break;
      final truncated = _truncate(item.content, maxCharsPerItem);
      final category = item.category ?? '记忆';
      final cost = truncated.length + category.length + 4; // "- [分类] "
      if (total + cost > maxTotalChars) continue;
      selected.add(item.copyWith(content: truncated));
      total += cost;
    }
    return selected;
  }

  /// 生成注入 system prompt 的记忆段落；没有记忆时返回空字符串。
  static String buildPromptSection(
    List<AiMemoryItem> memories, {
    String? userQuery,
  }) {
    final selected = selectMemories(memories, userQuery: userQuery);
    if (selected.isEmpty) return '';

    final formatted = selected
        .map((m) => '- [${m.category ?? '记忆'}] ${m.content}')
        .join('\n');

    return '''

【已沉淀的用户长期记忆（请极其主动地调用与结合这些记忆为用户服务）】：
$formatted

【记忆调用准则（必须更主动地调用记忆）】：
- 你必须非常主动地参考和调用上述已有记忆！当用户的提问或诉求与上述记忆相关时（如涉及宿舍位置、作息偏好、常用校区、备考目标、个人习惯等），直接结合记忆回答或自动选用对应参数，无需用户再次重复输入。
- 在回答中可以自然地体现你记得这些细节（例如“按照你之前提到的沁苑10栋502……”），让用户感受到个性化与贴心。''';
  }

  static Set<String> _tokens(String query) {
    if (query.isEmpty) return const <String>{};
    final result = <String>{query};
    for (final part in query.split(RegExp(r'[\s,，。！？!?;；:：、]+'))) {
      if (part.isNotEmpty) result.add(part);
    }
    // 简单中文二元切片，至少让“宿舍/药/课表”等词有打分机会。
    for (var i = 0; i + 2 <= query.length; i++) {
      result.add(query.substring(i, i + 2));
    }
    return result;
  }

  static String _truncate(String value, int maxChars) {
    if (value.length <= maxChars) return value;
    if (maxChars <= 1) return value.substring(0, maxChars);
    return '${value.substring(0, maxChars - 1)}…';
  }
}
