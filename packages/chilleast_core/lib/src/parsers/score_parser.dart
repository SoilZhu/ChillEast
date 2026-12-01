import '../models/score_model.dart';

/// Pure-Dart parser for YDJWXT semester list and score JSON payloads.
class ScoreParser {
  ScoreParser._();

  /// Parses YDJWXT `/njwhd/semesterList` `data` array into [SemesterModel] items.
  static List<SemesterModel> parseSemesterList(List<dynamic> list) {
    return list.whereType<Map>().map((raw) {
      final map = raw.cast<String, dynamic>();
      final id = map['semesterId']?.toString() ?? '';
      final name = map['semesterName']?.toString() ?? id;
      final isdqxq = map['isdqxq']?.toString() == '1';
      return SemesterModel(
        id: id,
        name: name,
        isActive: isdqxq,
      );
    }).toList();
  }

  /// Parses YDJWXT `/njwhd/student/termGPA` `data` array into [ScoreModel] items.
  static List<ScoreModel> parseScoreList(List<dynamic> rawList) {
    if (rawList.isEmpty) return const [];
    final first = rawList.first;
    if (first is! Map) return const [];
    final firstStudent = first.cast<String, dynamic>();
    final achievements = firstStudent['achievement'] as List<dynamic>? ?? const [];

    return achievements.whereType<Map>().map((raw) {
      final map = raw.cast<String, dynamic>();
      return ScoreModel(
        courseName: map['courseName']?.toString() ?? '未知课程',
        score: map['fraction']?.toString() ?? 'N/A',
        credit: map['credit']?.toString(),
        examType: map['examinationNature']?.toString() ?? '正常考试',
        curriculumAttributes: map['curriculumAttributes']?.toString(),
        courseNature: map['courseNature']?.toString(),
        courseCode: map['kcbh']?.toString(),
        id: map['cj0708id']?.toString(),
      );
    }).toList();
  }

  /// Checks whether a YDJWXT JSON response indicates an expired/invalid token.
  static bool isAuthError(String? code, String? msg) {
    if (code == '401' || code == '-1' || code == '0') return true;
    if (msg != null &&
        (msg.contains('登录') ||
            msg.contains('token') ||
            msg.contains('Token') ||
            msg.contains('失效'))) {
      return true;
    }
    return false;
  }
}
