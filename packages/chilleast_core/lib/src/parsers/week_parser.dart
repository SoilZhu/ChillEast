/// 周次解析工具类
class WeekParser {
  /// 解析周次字符串为周次列表
  ///
  /// 支持的格式：
  /// - "1-10(周)" → [1,2,3,4,5,6,7,8,9,10]
  /// - "1,3,5,7,9(周)" → [1,3,5,7,9]
  /// - "1-10,12-14(周)" → [1,2,3,4,5,6,7,8,9,10,12,13,14]
  /// - "1(周)" → [1]
  /// - "1-10,13(周)" → [1,2,3,4,5,6,7,8,9,10,13]
  /// - "1-8,10,12(周)" → [1,2,3,4,5,6,7,8,10,12]
  static List<int> parseWeeks(String weekString) {
    if (weekString.isEmpty) return [];

    // 移除 "(周)" 后缀和空格
    final cleaned =
        weekString.replaceAll('(周)', '').replaceAll(' ', '').trim();

    if (cleaned.isEmpty) return [];

    final weeks = <int>[];

    // 按逗号分割
    final parts = cleaned.split(',');

    for (var part in parts) {
      part = part.trim();
      if (part.isEmpty) continue;

      if (part.contains('-')) {
        // 范围格式：1-10
        final range = part.split('-');
        if (range.length == 2) {
          try {
            var start = int.parse(range[0]);
            var end = int.parse(range[1]);

            // 确保 start <= end
            if (start > end) {
              final temp = start;
              start = end;
              end = temp;
            }

            for (var i = start; i <= end; i++) {
              weeks.add(i);
            }
          } catch (_) {
            // 解析失败，跳过
            continue;
          }
        }
      } else {
        // 单个周次：1 或 13
        try {
          weeks.add(int.parse(part));
        } catch (_) {
          // 解析失败，跳过
          continue;
        }
      }
    }

    // 去重并排序
    return weeks.toSet().toList()..sort();
  }

  /// 将周次列表合并为紧凑的范围字符串，例如 `[1, 2, 3, 5]` → `"1-3,5"`。
  static String formatWeeksRange(List<int> weeks) {
    if (weeks.isEmpty) return '';
    final sorted = weeks.toSet().toList()..sort();
    final parts = <String>[];
    var i = 0;

    while (i < sorted.length) {
      final start = sorted[i];
      var end = start;

      while (i + 1 < sorted.length && sorted[i + 1] == end + 1) {
        i++;
        end = sorted[i];
      }

      parts.add(start == end ? '$start' : '$start-$end');
      i++;
    }

    return parts.join(',');
  }

  /// 将周次列表格式化为显示字符串
  static String formatWeeks(List<int> weeks) {
    if (weeks.isEmpty) return '';
    if (weeks.length == 1) {
      return '第${weeks[0]}周';
    }
    return '第${formatWeeksRange(weeks)}周';
  }

  /// 将周次列表格式化为 CourseModel 使用的标准格式，例如 "1-16(周)" 或 "1-4,6-16(周)"
  static String formatWeeksForCourse(List<int> weeks) {
    if (weeks.isEmpty) return '';
    return '${formatWeeksRange(weeks)}(周)';
  }
}
