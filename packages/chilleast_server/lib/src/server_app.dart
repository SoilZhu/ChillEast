import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'academic_routes.dart';
import 'auth_routes.dart';
import 'electricity_routes.dart';
import 'library_routes.dart';
import 'middleware.dart';
import 'study_routes.dart';

/// Builds the Shelf [Handler] for the local ChillEast campus API server.
Handler createCampusServerHandler({
  required ElectricityGateway electricityGateway,
  CampusSessionManager? sessionManager,
  TimetableGateway? timetableGateway,
  ScoreGateway? scoreGateway,
  ExamGateway? examGateway,
  ClassroomGateway? classroomGateway,
  HomeworkGateway? homeworkGateway,
  NoticeGateway? noticeGateway,
  LibraryGateway? libraryGateway,
  LibraryBookGateway? libraryBookGateway,
  String? localToken,
  bool restrictCorsToLocalhost = false,
  Set<String>? allowedOrigins,
}) {
  final router = Router(
    notFoundHandler: (Request request) {
      return jsonErrorResponse(
        statusCode: 404,
        code: 'not_found',
        message: 'Route not found: ${request.method} /${request.url.path}',
      );
    },
  );

  router.get('/health', (Request request) {
    return jsonOkResponse(<String, String>{
      'status': 'ok',
      'service': 'chilleast_server',
    });
  });

  Response apiHealthHandler(Request request) {
    return jsonOkResponse(<String, Object?>{
      'status': 'ok',
      'service': 'chilleast_server',
      'version': '1.0.0',
      'localOnly': true,
      'tokenGuardEnabled': localToken != null && localToken.trim().isNotEmpty,
    });
  }

  router.get('/api/health', apiHealthHandler);
  router.get('/api', apiHealthHandler);
  router.get('/api/', apiHealthHandler);

  if (sessionManager != null) {
    registerAuthRoutes(router, sessionManager);
  }
  registerElectricityRoutes(router, electricityGateway);
  registerAcademicRoutes(
    router,
    timetableGateway: timetableGateway,
    scoreGateway: scoreGateway,
    examGateway: examGateway,
    classroomGateway: classroomGateway,
  );
  registerStudyAndNoticeRoutes(
    router,
    homeworkGateway: homeworkGateway,
    noticeGateway: noticeGateway,
    sessionManager: sessionManager,
  );
  registerLibraryRoutes(
    router,
    libraryGateway: libraryGateway,
    libraryBookGateway: libraryBookGateway,
  );

  return const Pipeline()
      .addMiddleware(
        corsMiddleware(
          restrictToLocalhost: restrictCorsToLocalhost,
          allowedOrigins: allowedOrigins,
        ),
      )
      .addMiddleware(localTokenGuardMiddleware(expectedToken: localToken))
      .addMiddleware(jsonContentTypeMiddleware())
      .addMiddleware(errorMappingMiddleware())
      .addHandler(router.call);
}
