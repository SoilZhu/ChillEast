import 'package:chilleast_core/chilleast_core.dart' as core;

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/exceptions/app_exceptions.dart';

/// 课表 HTML 解析器（委托给 `chilleast_core` 的 [core.TimetableHtmlParser]）。
class TimetableHtmlParser {
  static List<core.CourseModel> parseTimetable(String htmlContent) {
    try {
      return core.TimetableHtmlParser.parseTimetable(
        htmlContent,
        logger: appCampusLogger,
      );
    } on core.CampusException catch (e) {
      throw ParseException(e.message);
    }
  }
}
