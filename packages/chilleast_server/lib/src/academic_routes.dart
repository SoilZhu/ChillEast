import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers academic HTTP endpoints on [router] backed by optional
/// `chilleast_core` gateways.
///
/// Routes aligned with `chilleast-browser`:
/// - `GET /api/academic/timetable`
/// - `GET /api/academic/scores`
/// - `GET /api/academic/semesters`
/// - `GET /api/academic/exams`
/// - `GET /api/academic/classrooms`
void registerAcademicRoutes(
  Router router, {
  TimetableGateway? timetableGateway,
  ScoreGateway? scoreGateway,
  ExamGateway? examGateway,
  ClassroomGateway? classroomGateway,
}) {
  if (timetableGateway != null) {
    final h = _TimetableHandler(timetableGateway);
    router.get('/api/academic/timetable', h.handleTimetable);
  }
  if (scoreGateway != null) {
    final h = _ScoreHandler(scoreGateway);
    router.get('/api/academic/scores', h.handleScores);
    router.get('/api/academic/semesters', h.handleSemesters);
  }
  if (examGateway != null) {
    final h = _ExamHandler(examGateway);
    router.get('/api/academic/exams', h.handleExams);
  }
  if (classroomGateway != null) {
    final h = _ClassroomHandler(classroomGateway);
    router.get('/api/academic/classrooms', h.handleClassrooms);
  }
}

class _TimetableHandler {
  const _TimetableHandler(this._gateway);

  final TimetableGateway _gateway;

  Future<Response> handleTimetable(Request request) async {
    final full = optionalBoolQueryParam(request, 'full', defaultValue: true);
    final week = optionalIntQueryParam(request, 'week', min: 1, max: 20);

    if (!full && week != null) {
      final raw = await _gateway.fetchRawWeekJson(week);
      return jsonOkResponse(<String, Object?>{
        'week': week,
        'full': false,
        'raw': raw,
      });
    }

    final result = await _gateway.fetchSemesterTimetable();
    return jsonOkResponse(<String, Object?>{
      'full': true,
      'weeksFetched': result.weeksFetched,
      if (result.firstWeekMonday != null)
        'firstWeekMonday': result.firstWeekMonday!.toIso8601String(),
      'courses': result.courses.map((c) => c.toJson()).toList(),
    });
  }
}

class _ScoreHandler {
  const _ScoreHandler(this._gateway);

  final ScoreGateway _gateway;

  Future<Response> handleSemesters(Request request) async {
    final semesters = await _gateway.fetchSemesterList();
    return jsonOkResponse(
      semesters
          .map(
            (s) => <String, Object?>{
              'id': s.id,
              'name': s.name,
              'value': s.value,
              'xq': s.xq,
              'isActive': s.isActive,
            },
          )
          .toList(),
    );
  }

  Future<Response> handleScores(Request request) async {
    var semester = optionalQueryParam(request, 'semester');
    if (semester == null || semester.isEmpty) {
      final semesters = await _gateway.fetchSemesterList();
      final active = semesters.where((s) => s.isActive).firstOrNull;
      semester = active?.id ?? (semesters.isNotEmpty ? semesters.first.id : '');
    }

    if (semester == 'all') {
      final semesters = await _gateway.fetchSemesterList();
      final allScores = <Map<String, Object?>>[];
      for (final sem in semesters) {
        final list = await _gateway.fetchScores(semester: sem.id);
        for (final score in list) {
          allScores.add(_scoreToJson(score, semester: sem.id));
        }
      }
      return jsonOkResponse(<String, Object?>{
        'semester': 'all',
        'scores': allScores,
      });
    }

    if (semester.isEmpty) {
      throw const NotFoundException('No semesters available for score query');
    }

    final scores = await _gateway.fetchScores(semester: semester);
    return jsonOkResponse(<String, Object?>{
      'semester': semester,
      'scores': scores.map((s) => _scoreToJson(s, semester: semester)).toList(),
    });
  }

  static Map<String, Object?> _scoreToJson(
    ScoreModel s, {
    String? semester,
  }) {
    return <String, Object?>{
      'courseName': s.courseName,
      'score': s.score,
      if (s.credit != null) 'credit': s.credit,
      if (s.dailyScore != null) 'dailyScore': s.dailyScore,
      if (s.examType != null) 'examType': s.examType,
      if (s.curriculumAttributes != null)
        'curriculumAttributes': s.curriculumAttributes,
      if (s.courseNature != null) 'courseNature': s.courseNature,
      if (s.courseCode != null) 'courseCode': s.courseCode,
      if (s.id != null) 'id': s.id,
      if (semester != null) 'semester': semester,
    };
  }
}

class _ExamHandler {
  const _ExamHandler(this._gateway);

  final ExamGateway _gateway;

  Future<Response> handleExams(Request request) async {
    final exams = await _gateway.fetchExams();
    return jsonOkResponse(exams.map((e) => e.toJson()).toList());
  }
}

class _ClassroomHandler {
  const _ClassroomHandler(this._gateway);

  final ClassroomGateway _gateway;

  Future<Response> handleClassrooms(Request request) async {
    final building = optionalQueryParam(request, 'building');
    final week = optionalQueryParam(request, 'week');
    final jc = optionalQueryParam(request, 'section') ??
        optionalQueryParam(request, 'jc');
    final day = optionalQueryParam(request, 'day');

    if (building == null || week == null || jc == null || day == null) {
      final options = await _gateway.fetchOptions();
      return jsonOkResponse(<String, Object?>{
        'isOptions': true,
        'buildings': options.buildings,
        'sections': options.sections,
        'weeks': options.weeks,
        'days': options.days,
      });
    }

    final classrooms = await _gateway.queryClassrooms(
      building: building,
      week: week,
      jc: jc,
      day: day,
    );
    final serialized = classrooms.map((c) => c.toJson()).toList();
    return jsonOkResponse(<String, Object?>{
      'classrooms': serialized,
      'data': serialized,
    });
  }
}
