import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:intl/intl.dart';
import '../models/exam_models.dart';

/// Pure-Dart parser for Chaoxing exam list & exam paper HTML pages.
class ExamParser {
  ExamParser._();

  static const String hostPrefix = 'https://mooc1-api.chaoxing.com';

  /// Builds canonical `task-exam` URL with host prefix, `ut=s`, and preserved fragment.
  static String buildTaskExamUrl(String rawData) {
    var url = rawData.trim();
    if (!url.startsWith('http')) {
      url = url.startsWith('/') ? '$hostPrefix$url' : '$hostPrefix/$url';
    }
    final parts = url.split('#');
    var base = parts.first;
    final fragment = parts.length > 1 ? parts.sublist(1).join('#') : null;

    try {
      final uri = Uri.parse(base);
      if (!uri.queryParameters.containsKey('ut')) {
        final newParams = Map<String, String>.from(uri.queryParameters);
        newParams['ut'] = 's';
        base = uri.replace(queryParameters: newParams).toString();
      }
    } catch (_) {}
    return fragment != null ? '$base#$fragment' : base;
  }

  /// Parses Chaoxing exam list HTML into raw item maps.
  static List<Map<String, String>> parseExamListHtml(String html) {
    final document = html_parser.parse(html);
    final listItems = document.querySelectorAll(
      'ul.ks_list li, .ks_list li, li[data*="task-exam"]',
    );

    final items = <Map<String, String>>[];

    for (final li in listItems) {
      final rawData = li.attributes['data']?.trim() ?? '';
      if (rawData.isEmpty) continue;

      final dataUrl = buildTaskExamUrl(rawData);

      var title = li.attributes['title']?.trim() ?? '';
      if (title.isEmpty) {
        final dt = li.querySelector('dt');
        if (dt != null) {
          title = dt.text.trim();
        }
      }
      if (title.isEmpty) {
        final aria =
            li.querySelector('dl.ks_text')?.attributes['aria-label'] ?? '';
        final m = RegExp(r'考试名称[：:]\s*([^;]+)').firstMatch(aria);
        if (m != null) {
          title = m.group(1)?.trim() ?? '';
        }
      }

      var status = li.querySelector('.ks_state')?.text.trim() ?? '';
      if (status.isEmpty) {
        final aria =
            li.querySelector('dl.ks_text')?.attributes['aria-label'] ?? '';
        final m = RegExp(r'考试状态[：:]\s*([^;]+)').firstMatch(aria);
        if (m != null) {
          status = m.group(1)?.trim() ?? '';
        }
      }

      final stopExam = li.attributes['data-stopexam']?.trim() ?? '0';

      var id = '';
      try {
        final uri = Uri.parse(dataUrl);
        id = uri.queryParameters['taskrefId'] ??
            uri.queryParameters['examId'] ??
            '';
      } catch (_) {}
      if (id.isEmpty) {
        id = dataUrl;
      }

      items.add({
        'id': id,
        'title': title,
        'dataUrl': dataUrl,
        'status': status,
        'stopExam': stopExam,
      });
    }

    return items;
  }

  /// Removes dynamic server clock elements so they are never mistaken for exam times.
  static void excludeDynamicNowTime(dom.Document document) {
    document
        .querySelectorAll('#dynamicNowTime, .dynamicNowTime, .paper_time')
        .forEach((el) => el.remove());
  }

  /// Parses exam detail HTML containing `watermark-wrapper` and `z-index:100` block.
  static ExamDetailInfo? parseExamDetailHtml(String html) {
    final document = html_parser.parse(html);
    excludeDynamicNowTime(document);

    final wmElement =
        document.querySelector('#watermark-wrapper, .watermark-wrapper');

    dom.Element? targetContainer;
    if (wmElement != null) {
      var sibling = wmElement.nextElementSibling;
      while (sibling != null) {
        final style = sibling.attributes['style'] ?? '';
        if (style.replaceAll(' ', '').contains('z-index:100') ||
            style.contains('z-index')) {
          targetContainer = sibling;
          break;
        }
        sibling = sibling.nextElementSibling;
      }

      if (targetContainer == null && wmElement.parent != null) {
        targetContainer = wmElement.parent!.querySelector(
          'div[style*="z-index:100"], div[style*="z-index: 100"], div[style*="z-index"]',
        );
      }
    }

    targetContainer ??= document.querySelector(
      'div[style*="z-index:100"], div[style*="z-index: 100"]',
    );

    final containerText = targetContainer?.text ?? '';
    final searchScope =
        containerText.isNotEmpty ? containerText : (document.body?.text ?? '');

    final startMatch = RegExp(
      r'领取时间[：:]\s*(?:<[^>]+>\s*)*(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}(?::\d{2})?)',
    ).firstMatch(searchScope);
    final endMatch = RegExp(
      r'提交时间[：:]\s*(?:<[^>]+>\s*)*(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}(?::\d{2})?)',
    ).firstMatch(searchScope);

    DateTime? startTime;
    DateTime? endTime;
    final rawTimeStrs = <String>[];
    final allTimes = <DateTime>[];

    if (startMatch != null) {
      final sStr = startMatch.group(1)!;
      final parsed = parseDateTimeString(sStr);
      if (parsed != null) {
        startTime = parsed;
        rawTimeStrs.add(sStr);
        allTimes.add(parsed);
      }
    }

    if (endMatch != null) {
      final eStr = endMatch.group(1)!;
      final parsed = parseDateTimeString(eStr);
      if (parsed != null) {
        endTime = parsed;
        rawTimeStrs.add(eStr);
        allTimes.add(parsed);
      }
    }

    if (startTime == null && targetContainer != null) {
      final timePattern =
          RegExp(r'\b\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}(?::\d{2})?\b');
      for (final m in timePattern.allMatches(targetContainer.text)) {
        final str = m.group(0)!;
        final parsed = parseDateTimeString(str);
        if (parsed != null) {
          rawTimeStrs.add(str);
          allTimes.add(parsed);
        }
      }
      if (allTimes.isNotEmpty) {
        startTime = allTimes.first;
        endTime = allTimes.length > 1 ? allTimes[1] : null;
      }
    }

    if (startTime == null) {
      return null;
    }

    String? studentName;
    String? studentId;
    final nameMatch = RegExp(r'姓名[：:]\s*([^\s<]+)').firstMatch(searchScope);
    if (nameMatch != null) {
      studentName = nameMatch.group(1)?.trim();
    }
    final idMatch = RegExp(r'学号[：:]\s*([^\s<]+)').firstMatch(searchScope);
    if (idMatch != null) {
      studentId = idMatch.group(1)?.trim();
    }

    return ExamDetailInfo(
      startTime: startTime,
      endTime: endTime,
      allTimes: allTimes,
      rawTimeStrs: rawTimeStrs,
      studentName: studentName,
      studentId: studentId,
    );
  }

  /// Whether an exam status string indicates a pending or unstarted exam.
  static bool isPendingOrUnfinished(String status) {
    final s = status.trim();
    if (s.isEmpty) return false;
    if (s == '已完成' ||
        s == '已结束' ||
        s.contains('已完成') ||
        s.contains('已结束')) {
      return false;
    }
    return s == '未开始' ||
        s == '进行中' ||
        s == '未交' ||
        s == '待考' ||
        s == '待考试' ||
        s == '考试中' ||
        s.contains('未开始') ||
        s.contains('进行') ||
        s.contains('待考') ||
        s.contains('未交');
  }

  /// Whether [exam] starts on or after today's 00:00:00 (or has no time).
  static bool isUpcomingOrToday(ExamScheduleModel exam, [DateTime? now]) {
    if (exam.time == null) return true;
    final current = now ?? DateTime.now();
    final todayStart = DateTime(current.year, current.month, current.day);
    return !exam.time!.isBefore(todayStart);
  }

  /// Filters [exams] to only upcoming or today's exams (plus undated ones).
  static List<ExamScheduleModel> filterUpcomingAndToday(
    List<ExamScheduleModel> exams, [
    DateTime? now,
  ]) {
    return exams.where((e) => isUpcomingOrToday(e, now)).toList();
  }

  /// Parses `yyyy-MM-dd HH:mm:ss` or `yyyy-MM-dd HH:mm` or ISO-like strings.
  static DateTime? parseDateTimeString(String str) {
    final clean = str.trim();
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parse(clean);
    } catch (_) {
      try {
        return DateFormat('yyyy-MM-dd HH:mm').parse(clean);
      } catch (_) {
        try {
          return DateTime.tryParse(clean.replaceFirst(' ', 'T'));
        } catch (_) {
          return null;
        }
      }
    }
  }
}
