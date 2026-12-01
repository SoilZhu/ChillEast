import '../models/dormitory_models.dart';

/// Pure-Dart HTML parser for `gy.hunau.edu.cn/wap/main/wyDorm`.
class DormitoryParser {
  DormitoryParser._();

  /// Checks whether the HTML response looks like a valid `wyDorm` page.
  static bool isBedHtmlValid(int statusCode, String content) {
    if (statusCode != 200) return false;
    return content.contains('我的床位') ||
        content.contains('createRow') ||
        content.contains('SFSchCalendar') ||
        content.contains('wyDorm');
  }

  /// Parses `wyDorm` HTML into [DormitoryInfo].
  static DormitoryInfo parseHtml(String html) {
    // 1. 过滤单行注释与块注释，防止匹配到被注释的代码 (例如 // view.createRow("ssl", "宿舍楼", "未安排床位");)
    final withoutBlockComments = html.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    final cleanLines = <String>[];
    for (final line in withoutBlockComments.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('//')) continue;
      cleanLines.add(line);
    }
    final cleanText = cleanLines.join('\n');

    // 2. 学年与学期
    final xnMatch =
        RegExp(r'''SFSchCalendar\.curXn\s*=\s*["']([^"']*)["']''').firstMatch(cleanText);
    final xqMatch =
        RegExp(r'''SFSchCalendar\.curXq\s*=\s*["']([^"']*)["']''').firstMatch(cleanText);
    final xqMcMatch =
        RegExp(r'''SFSchCalendar\.curXqMc\s*=\s*["']([^"']*)["']''').firstMatch(cleanText);
    final chMatch = RegExp(r'''var\s+ch\s*=\s*["']([^"']*)["']''').firstMatch(cleanText);

    final academicYear = xnMatch?.group(1)?.trim();
    final termCode = xqMatch?.group(1)?.trim();
    final termName = xqMcMatch?.group(1)?.trim();
    final bedVar = chMatch?.group(1)?.trim() ?? '';

    // 3. 提取所有 view.createRow(code, label, value)
    final rowRegex = RegExp(
        r'''view\.createRow\s*\(\s*["']([^"']*)["']\s*,\s*["']([^"']*)["']\s*,\s*["']([^"']*)["']\s*\)''');
    final rowMatches = rowRegex.allMatches(cleanText);

    final fields = <DormitoryField>[];
    String? building;
    String? unit;
    String? floor;
    String? room;
    String? bed;

    for (final m in rowMatches) {
      final code = m.group(1)?.trim() ?? '';
      final label = m.group(2)?.trim() ?? '';
      final value = m.group(3)?.trim() ?? '';

      fields.add(DormitoryField(code: code, label: label, value: value));

      switch (code) {
        case 'ssl':
          building = value.isNotEmpty ? value : null;
          break;
        case 'dy':
          unit = value.isNotEmpty ? value : null;
          break;
        case 'lc':
          floor = value.isNotEmpty ? value : null;
          break;
        case 'fj':
          room = value.isNotEmpty ? value : null;
          break;
        case 'ch':
          bed = value.isNotEmpty ? value : null;
          break;
      }
    }

    if ((bed == null || bed.isEmpty) && bedVar.isNotEmpty) {
      bed = bedVar;
    }

    final isAssigned = (bed != null &&
            bed.isNotEmpty &&
            bed != '未安排床位' &&
            building != null &&
            !building.contains('未安排')) ||
        (room != null && room.isNotEmpty && building != null);

    return DormitoryInfo(
      isAssigned: isAssigned,
      building: building,
      unit: unit,
      floor: floor,
      room: room,
      bed: bed,
      academicYear: academicYear,
      termCode: termCode,
      termName: termName,
      fields: fields,
    );
  }
}
