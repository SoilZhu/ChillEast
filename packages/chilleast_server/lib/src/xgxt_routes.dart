import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Maximum allowed attachment size (8 MB), aligned with `chilleast-browser`.
const int _maxAttachmentBytes = 8 * 1024 * 1024;

/// Registers XGXT student leave and questionnaire HTTP endpoints on [router].
///
/// Routes aligned with `chilleast-browser`:
/// - `GET /api/xgxt/leave`
/// - `POST /api/xgxt/leave`
/// - `GET /api/xgxt/leave/types`
/// - `GET /api/xgxt/leave/duration`
/// - `POST /api/xgxt/leave/delete`
/// - `GET /api/xgxt/questionnaires`
/// - `GET /api/xgxt/questionnaires/detail`
/// - `POST /api/xgxt/questionnaires/submit`
void registerXgxtRoutes(
  Router router, {
  LeaveGateway? leaveGateway,
  QuestionnaireGateway? questionnaireGateway,
}) {
  if (leaveGateway != null) {
    final h = _LeaveHandler(leaveGateway);
    router.get('/api/xgxt/leave', h.handleList);
    router.post('/api/xgxt/leave', h.handleSubmit);
    router.get('/api/xgxt/leave/types', h.handleTypes);
    router.get('/api/xgxt/leave/duration', h.handleDuration);
    router.post('/api/xgxt/leave/delete', h.handleDelete);
  }
  if (questionnaireGateway != null) {
    final h = _QuestionnaireHandler(questionnaireGateway);
    router.get('/api/xgxt/questionnaires', h.handleList);
    router.get('/api/xgxt/questionnaires/detail', h.handleDetail);
    router.post('/api/xgxt/questionnaires/submit', h.handleSubmit);
  }
}

class _LeaveHandler {
  const _LeaveHandler(this._gateway);

  final LeaveGateway _gateway;

  Future<Response> handleList(Request request) async {
    final records = await _gateway.fetchList();
    return jsonOkResponse(records.map((r) => r.toJson()).toList());
  }

  Future<Response> handleTypes(Request request) async {
    final types = await _gateway.fetchTypes();
    return jsonOkResponse(types.map((t) => t.toJson()).toList());
  }

  Future<Response> handleDuration(Request request) async {
    final start = requireQueryParam(request, 'start');
    final end = requireQueryParam(request, 'end');
    final duration = await _gateway.calculate(start, end);
    return jsonOkResponse(duration.toJson());
  }

  Future<Response> handleSubmit(Request request) async {
    final body = await readJsonBody(request);
    final rawFields = body['fields'];
    if (rawFields is! Map) {
      throw const BadRequestException('缺少 fields 字段');
    }

    final fields = <String, String>{};
    rawFields.forEach((key, value) {
      fields[key.toString()] = value == null ? '' : value.toString();
    });

    List<int>? attachmentBytes;
    String? attachmentFilename;
    final rawAttachment = body['attachment'];
    if (rawAttachment != null) {
      if (rawAttachment is! Map) {
        throw const BadRequestException('附件格式错误');
      }
      final filename = rawAttachment['filename']?.toString().trim() ?? '';
      final contentBase64 =
          rawAttachment['contentBase64']?.toString().trim() ?? '';
      if (filename.isEmpty || contentBase64.isEmpty) {
        throw const BadRequestException('附件缺少 filename 或 contentBase64');
      }
      try {
        attachmentBytes = base64Decode(contentBase64);
      } on FormatException {
        throw const BadRequestException('附件 base64 解码失败');
      }
      if (attachmentBytes.length > _maxAttachmentBytes) {
        throw PayloadTooLargeException(
          '附件超过 ${_maxAttachmentBytes ~/ (1024 * 1024)}MB 上限',
        );
      }
      attachmentFilename = filename;
    }

    await _gateway.submit(
      fields: fields,
      attachmentBytes: attachmentBytes,
      attachmentFilename: attachmentFilename,
    );
    return jsonOkResponse(const <String, Object?>{'submitted': true});
  }

  Future<Response> handleDelete(Request request) async {
    final body = await readJsonBody(request);
    final id = requireStringField(body, 'id');
    await _gateway.delete(id);
    return jsonOkResponse(const <String, Object?>{'deleted': true});
  }
}

class _QuestionnaireHandler {
  const _QuestionnaireHandler(this._gateway);

  final QuestionnaireGateway _gateway;

  Future<Response> handleList(Request request) async {
    final list = await _gateway.fetchList();
    return jsonOkResponse(list.map((q) => q.toJson()).toList());
  }

  Future<Response> handleDetail(Request request) async {
    final taskTime = requireQueryParam(request, 'taskTime');
    final list = await _gateway.fetchList();
    final item = list.where((q) => q.taskTimeM == taskTime).firstOrNull;
    if (item == null) {
      throw NotFoundException('未找到 taskTime=$taskTime 的问卷');
    }
    final detail = await _gateway.fetchDetail(item);
    return jsonOkResponse(detail.toJson());
  }

  Future<Response> handleSubmit(Request request) async {
    final body = await readJsonBody(request);
    final taskTime = requireStringField(body, 'taskTime');
    final rawAnswers = body['answers'];
    if (rawAnswers is! Map) {
      throw const BadRequestException('缺少 answers 字段');
    }

    final list = await _gateway.fetchList();
    final item = list.where((q) => q.taskTimeM == taskTime).firstOrNull;
    if (item == null) {
      throw NotFoundException('未找到 taskTime=$taskTime 的问卷');
    }
    final detail = await _gateway.fetchDetail(item);

    await _gateway.submit(
      detail: detail,
      answers: rawAnswers.cast<String, dynamic>(),
    );
    return jsonOkResponse(const <String, Object?>{'submitted': true});
  }
}
