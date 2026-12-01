import 'package:html/parser.dart' as html_parser;
import '../models/classroom_models.dart';

/// Pure-Dart parser for HUNAU portal empty classroom HTML and JSON payloads.
class ClassroomParser {
  ClassroomParser._();

  /// Parses filter options from `/pc/view/kxClassRoomIndex` HTML.
  static ClassroomInquiryOptions parseInquiryOptionsHtml(String html) {
    final document = html_parser.parse(html);

    final buildings = document
        .querySelectorAll('#jxlCondition a')
        .map((e) => e.text.trim())
        .toList();

    final sections = document
        .querySelectorAll('#jcCondition a')
        .map((e) => e.text.trim())
        .toList();

    final weeks = document
        .querySelectorAll('#zcCondition a')
        .map((e) => e.text.trim())
        .toList();

    final days = document.querySelectorAll('#weekCondition a').map((e) {
      return <String, String>{
        'label': e.text.trim(),
        'value': e.attributes['data-value'] ?? '',
      };
    }).toList();

    return ClassroomInquiryOptions(
      buildings: buildings,
      sections: sections,
      weeks: weeks,
      days: days,
    );
  }

  /// Parses `/pc/view/refreshKxClassRoom` JSON response into [ClassroomModel] list.
  static List<ClassroomModel> parseClassroomsJson(Map<String, dynamic> json) {
    final data = json['data'] as List<dynamic>? ?? const [];
    return data
        .whereType<Map>()
        .map((raw) => ClassroomModel.fromJson(raw.cast<String, dynamic>()))
        .toList();
  }
}
