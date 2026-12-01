import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/course_model.dart';

/// Pure-Dart parser for legacy HTML timetable pages.
class TimetableHtmlParser {
  TimetableHtmlParser._();

  /// Parses an HTML timetable document into a list of [CourseModel]s.
  static List<CourseModel> parseTimetable(
    String htmlContent, {
    CampusLogger? logger,
  }) {
    try {
      final document = html_parser.parse(htmlContent);
      final courses = <CourseModel>[];

      logger?.call(
        CampusLogLevel.debug,
        'HTML content length: ${htmlContent.length}',
      );

      var table = document.querySelector('table#timetable');
      if (table == null) {
        logger?.call(
          CampusLogLevel.warning,
          'Table #timetable not found, trying alternative selectors...',
        );
        table = document.querySelector('table') ??
            document.querySelector('.kbtable') ??
            document.querySelector('[class*="timetable"]');
        if (table == null) {
          throw const UpstreamChangedException('未找到课表表格');
        }
      }

      final rows = table.querySelectorAll('tr');
      for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
        final cells = rows[rowIndex].querySelectorAll('td');
        for (var dayIndex = 0; dayIndex < cells.length; dayIndex++) {
          final dayOfWeek = dayIndex + 1;
          final hiddenDivs = cells[dayIndex].querySelectorAll('div.kbcontent');

          for (final div in hiddenDivs) {
            final courseId = div.id;
            if (courseId.isEmpty) continue;

            final idParts = courseId.split('-');
            if (idParts.length < 3) continue;

            final slot = int.tryParse(idParts.last);
            if (slot == null) continue;

            final courseBlocks = div.innerHtml.split(RegExp(r'-{5,}<br>'));
            for (var blockIndex = 0;
                blockIndex < courseBlocks.length;
                blockIndex++) {
              final blockHtml = courseBlocks[blockIndex].trim();
              if (blockHtml.isEmpty || blockHtml == '&nbsp;') continue;

              final blockId = courseBlocks.length > 1
                  ? '${courseId}_block${blockIndex + 1}'
                  : courseId;

              final tempDiv = dom.Element.html('<div>$blockHtml</div>');
              final courseName = _extractCourseName(tempDiv);
              if (courseName.isEmpty || courseName == '\u00a0') continue;

              final teacher = _extractFontText(tempDiv, '教师');
              final weekPeriodText = _extractFontText(tempDiv, '周次(节次)');
              final (weeks, periods) = _parseWeeksAndPeriods(weekPeriodText);
              final classroom = _extractFontText(tempDiv, '教室');
              final (startPeriod, endPeriod) =
                  _calculatePeriods(slot, periods);

              courses.add(CourseModel(
                id: blockId,
                name: courseName,
                teacher: teacher,
                classroom: classroom,
                weeks: weeks,
                periods: periods,
                dayOfWeek: dayOfWeek,
                startPeriod: startPeriod,
                endPeriod: endPeriod,
              ));
            }
          }
        }
      }

      return courses;
    } catch (e, st) {
      if (e is CampusException) rethrow;
      throw UpstreamChangedException('课表 HTML 解析失败: $e', null, e, st);
    }
  }

  static String _extractCourseName(dom.Element div) {
    final innerHtml = div.innerHtml;
    final brSlashIndex = innerHtml.indexOf('<br/>');
    final brIndex = innerHtml.indexOf('<br>');

    var firstBrIndex = -1;
    if (brSlashIndex >= 0 && brIndex >= 0) {
      firstBrIndex = brSlashIndex < brIndex ? brSlashIndex : brIndex;
    } else if (brSlashIndex >= 0) {
      firstBrIndex = brSlashIndex;
    } else if (brIndex >= 0) {
      firstBrIndex = brIndex;
    }

    if (firstBrIndex > 0) {
      return innerHtml.substring(0, firstBrIndex).trim();
    }
    return div.text.trim();
  }

  static String _extractFontText(dom.Element div, String title) {
    for (final font in div.querySelectorAll('font')) {
      if (font.attributes['title'] == title) {
        return font.text.trim();
      }
    }
    return '';
  }

  static (String, String) _parseWeeksAndPeriods(String text) {
    final weekMatch = RegExp(r'([\d,\-]+)\(周\)').firstMatch(text);
    final periodMatch =
        RegExp(r'\[(\d+(?:-\d+)?(?:-\d+)*(?:-\d+)*)节\]').firstMatch(text);

    final weeks = weekMatch != null ? '${weekMatch.group(1)}(周)' : '';
    final periods = periodMatch != null ? periodMatch.group(1)! : '';
    return (weeks, periods);
  }

  static (int, int) _calculatePeriods(int slot, String periods) {
    if (periods.isNotEmpty) {
      final parts = periods.split('-');
      if (parts.length >= 2) {
        final start = int.tryParse(parts.first) ?? 1;
        final end = int.tryParse(parts.last) ?? 2;
        return (start, end);
      }
    }
    final start = (slot - 1) * 2 + 1;
    return (start, start + 1);
  }
}
