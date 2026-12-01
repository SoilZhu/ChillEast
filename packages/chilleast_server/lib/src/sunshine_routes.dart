import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers Sunshine Service HTTP endpoints on [router].
///
/// Supports both `/api/campus/sunshine/*` (matching `chilleast-browser`) and
/// `/api/sunshine/*`.
void registerSunshineRoutes(Router router, SunshineGateway gateway) {
  final h = _SunshineHandler(gateway);
  for (final prefix in const ['/api/campus/sunshine', '/api/sunshine']) {
    router.get('$prefix/departments', h.handleDepartments);
    router.get('$prefix/letters', h.handleLetters);
    router.get('$prefix/detail', h.handleDetail);
    router.post('$prefix/submit', h.handleSubmit);
  }
}

class _SunshineHandler {
  const _SunshineHandler(this._gateway);

  final SunshineGateway _gateway;

  Future<Response> handleDepartments(Request request) async {
    final form = await _gateway.fetchForm();
    return jsonOkResponse(<String, Object?>{
      'identity': form.identity.toJson(),
      'departments': form.departments.map((d) => d.toJson()).toList(),
    });
  }

  Future<Response> handleLetters(Request request) async {
    final results = await Future.wait<Object?>([
      _gateway.fetchLetters(),
      _gateway.fetchStatistics(),
    ]);
    final letters = results[0] as List<SunshineLetter>;
    final statistics = results[1] as SunshineStatistics;

    return jsonOkResponse(<String, Object?>{
      'letters': letters.map((l) => l.toJson()).toList(),
      'statistics': statistics.toJson(),
    });
  }

  Future<Response> handleDetail(Request request) async {
    final id = requireQueryParam(request, 'id');
    final detail = await _gateway.fetchTicketDetail(id);
    return jsonOkResponse(<String, Object?>{
      'detail': detail.toJson(),
    });
  }

  Future<Response> handleSubmit(Request request) async {
    final body = await readJsonBody(request);
    final title = requireStringField(body, 'title');
    final content = requireStringField(body, 'content');
    final depCode = requireStringField(body, 'departmentCode');
    final type = optionalStringField(body, 'type') ?? '1';
    final phone = optionalStringField(body, 'phone') ?? '';
    final email = optionalStringField(body, 'email') ?? '';
    final finishTime =
        optionalStringField(body, 'finishTime') ?? _defaultFinishTime();

    final form = await _gateway.fetchForm();
    final department = form.departments
        .where((d) => d.code == depCode || d.name == depCode)
        .firstOrNull;
    if (department == null) {
      throw BadRequestException('找不到部门编码为 $depCode 的受理单位');
    }

    final result = await _gateway.submit(
      identity: form.identity,
      department: department,
      type: type,
      title: title,
      content: content,
      phone: phone,
      email: email,
      finishTime: finishTime,
    );

    if (result == '1' || result == '2') {
      return jsonOkResponse(<String, Object?>{
        'success': true,
        'result': result,
        'message': '信件提交成功',
      });
    }
    throw const BadRequestException(
      '提交未成功或已被服务端拒绝',
      code: 'sunshine_rejected',
    );
  }

  static String _defaultFinishTime() {
    final target = DateTime.now().add(const Duration(days: 7));
    final m = target.month.toString().padLeft(2, '0');
    final d = target.day.toString().padLeft(2, '0');
    return '${target.year}-$m-$d';
  }
}
