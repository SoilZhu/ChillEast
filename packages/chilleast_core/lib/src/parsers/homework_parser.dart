import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import '../models/homework_models.dart';

/// Pure-Dart parser for Chaoxing `/mooc-ans/work/stu-work` HTML pages.
class HomeworkParser {
  HomeworkParser._();

  /// Parses homework list items from HTML.
  static List<HomeworkModel> parseHomeworkListHtml(
    String html, {
    required String studentId,
    DateTime? now,
    void Function(Object error)? onItemError,
  }) {
    final document = html_parser.parse(html);
    final listItems = document.querySelectorAll('li[onclick^="goTask"]');
    final currentTime = now ?? DateTime.now();
    final results = <HomeworkModel>[];

    for (final li in listItems) {
      try {
        final dataUrl = li.attributes['data'] ?? '';
        final imgPath =
            li.querySelector('.spanImg img')?.attributes['src'] ?? '';
        final isGray = imgPath.contains('task-work-gray.png');

        final contentDiv = li.querySelector('div[role="option"]');
        if (contentDiv == null) continue;

        final title = contentDiv.querySelector('p')?.text.trim() ?? '';
        final statusText = contentDiv.querySelector('span.status')?.text.trim() ??
            contentDiv
                .querySelectorAll('span')
                .firstWhere(
                  (e) => !e.attributes.containsKey('class'),
                  orElse: () => dom.Element.tag('span'),
                )
                .text
                .trim();

        var courseName = '';
        var remainTimeStr = '';

        for (final span in contentDiv.querySelectorAll('span')) {
          final text = span.text.trim();
          if (text.startsWith('《') && text.endsWith('》')) {
            courseName = text;
          } else if (text.contains('剩余') ||
              text.contains('小时') ||
              text.contains('分钟')) {
            remainTimeStr = text;
          }
        }

        final HomeworkStatus status;
        if (statusText != '未提交') {
          status = HomeworkStatus.completed;
        } else if (!isGray && remainTimeStr.isNotEmpty) {
          status = HomeworkStatus.pending;
        } else {
          status = HomeworkStatus.archived;
        }

        final endTime = remainTimeStr.isNotEmpty
            ? parseRemainTime(remainTimeStr, currentTime)
            : null;

        final id = dataUrl.isNotEmpty ? dataUrl : '$courseName|$title';
        final finalUrl = transformDataUrl(dataUrl);

        results.add(HomeworkModel(
          id: id,
          courseName: courseName,
          title: title,
          endTime: endTime,
          status: status,
          studentId: studentId,
          rawTimeStr: remainTimeStr,
          dataUrl: finalUrl,
        ));
      } catch (e) {
        onItemError?.call(e);
      }
    }

    return results;
  }

  /// Transforms Android task URL to mobile web URL.
  static String transformDataUrl(String url) {
    if (url.isEmpty) return '';
    try {
      final uri = Uri.parse(url);
      final taskrefId = uri.queryParameters['taskrefId'];
      final courseId = uri.queryParameters['courseId'];
      final classId = uri.queryParameters['clazzId'];

      if (taskrefId != null && courseId != null && classId != null) {
        return 'https://mooc1-api.chaoxing.com/mooc-ans/work/phone/task-work'
            '?taskrefId=$taskrefId&courseId=$courseId&classId=$classId&ut=s';
      }
      return url;
    } catch (_) {
      return url;
    }
  }

  /// Parses strings like `"剩余194小时34分钟"` or `"剩余2天3小时"` relative to [now].
  static DateTime? parseRemainTime(String str, DateTime now) {
    try {
      final clean = str.replaceFirst('剩余', '');
      var totalMinutes = 0;

      final dayMatch = RegExp(r'(\d+)天').firstMatch(clean);
      final hourMatch = RegExp(r'(\d+)小时').firstMatch(clean);
      final minuteMatch = RegExp(r'(\d+)分钟').firstMatch(clean);

      if (dayMatch != null) {
        totalMinutes += int.parse(dayMatch.group(1)!) * 24 * 60;
      }
      if (hourMatch != null) {
        totalMinutes += int.parse(hourMatch.group(1)!) * 60;
      }
      if (minuteMatch != null) {
        totalMinutes += int.parse(minuteMatch.group(1)!);
      }

      if (totalMinutes == 0) return null;
      return now.add(Duration(minutes: totalMinutes + 1));
    } catch (_) {
      return null;
    }
  }
}
