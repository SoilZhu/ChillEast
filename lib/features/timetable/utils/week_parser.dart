import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';
import '../../../core/utils/l10n_extension.dart';

export 'package:chilleast_core/chilleast_core.dart' show WeekParser;

/// 将周次列表格式化为本地化显示字符串
String formatWeeksLocalized(BuildContext context, List<int> weeks) {
  if (weeks.isEmpty) return '';

  if (weeks.length == 1) {
    return context.l10n.weekNumber(weeks[0]);
  }

  return context.l10n.weeksRange(WeekParser.formatWeeksRange(weeks));
}
