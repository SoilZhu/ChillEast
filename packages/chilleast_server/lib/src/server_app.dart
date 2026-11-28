import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'electricity_routes.dart';
import 'middleware.dart';

/// Builds the Shelf [Handler] for the local ChillEast campus API server.
Handler createCampusServerHandler({
  required ElectricityGateway electricityGateway,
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

  registerElectricityRoutes(router, electricityGateway);

  return const Pipeline()
      .addMiddleware(corsMiddleware())
      .addMiddleware(jsonContentTypeMiddleware())
      .addMiddleware(errorMappingMiddleware())
      .addHandler(router.call);
}
