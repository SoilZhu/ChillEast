import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers campus repair platform HTTP endpoints on [router].
///
/// Supports both `/api/campus/repair/*` (matching `chilleast-browser`) and
/// `/api/repair/*`.
void registerRepairRoutes(Router router, RepairGateway gateway) {
  final h = _RepairHandler(gateway);
  for (final prefix in const ['/api/campus/repair', '/api/repair']) {
    router.get('$prefix/catalogs', h.handleCatalogs);
    router.get('$prefix/orders', h.handleOrders);
    router.get('$prefix/orders/detail', h.handleOrderDetail);
    router.post('$prefix/cancel', h.handleCancel);
    router.post('$prefix/submit', h.handleSubmit);
  }
}

class _RepairHandler {
  const _RepairHandler(this._gateway);

  final RepairGateway _gateway;

  Future<Response> handleCatalogs(Request request) async {
    return jsonOkResponse(
      RepairCatalogs.catalogs
          .map(
            (c) => <String, Object?>{
              'id': c.id,
              'title': c.title,
              'subtitle': c.subtitle,
              'department': c.department,
              'processId': c.processId,
            },
          )
          .toList(),
    );
  }

  Future<Response> handleOrders(Request request) async {
    final ongoing =
        optionalBoolQueryParam(request, 'ongoing', defaultValue: true);
    final isDraft =
        optionalBoolQueryParam(request, 'isDraft', defaultValue: false);
    final page = optionalIntQueryParam(request, 'page', min: 1) ?? 1;
    final size = optionalIntQueryParam(request, 'size', min: 1, max: 50) ?? 20;

    final orders = await _gateway.fetchOrders(
      ongoing: ongoing,
      isDraft: isDraft,
      pageIndex: page,
      pageSize: size,
    );
    return jsonOkResponse(orders.map(_formatOrderSummary).toList());
  }

  Future<Response> handleOrderDetail(Request request) async {
    final orderId = requireQueryParam(request, 'id');
    final order = await _gateway.fetchOrderDetailById(orderId);
    return jsonOkResponse(_formatOrderDetail(order));
  }

  Future<Response> handleCancel(Request request) async {
    final body = await readJsonBody(request);
    final orderId = requireStringField(body, 'orderId');
    final order = await _gateway.fetchOrderDetailById(orderId);
    final ok = await _gateway.cancelOrder(order);
    if (!ok) {
      throw const CampusException('取消工单失败', code: 'cancel_failed');
    }
    return jsonOkResponse(const <String, Object?>{'message': '工单已成功取消'});
  }

  Future<Response> handleSubmit(Request request) async {
    final body = await readJsonBody(request);
    final catalogInput = optionalStringField(body, 'catalog') ?? '';
    final description = requireStringField(body, 'description');
    final location = optionalStringField(body, 'location') ?? '';
    final title = optionalStringField(body, 'title') ??
        (description.length > 24
            ? description.substring(0, 24)
            : description);
    final phone = optionalStringField(body, 'phone') ?? '';

    final catalog = RepairCatalogs.catalogs
            .where((c) => c.id == catalogInput || c.title == catalogInput)
            .firstOrNull ??
        RepairCatalogs.catalogs.first;

    final session = await _gateway.loadForm(catalog);

    var uploadedCount = 0;
    final imageBase64 = optionalStringField(body, 'imageBase64');
    if (imageBase64 != null) {
      final uploadField =
          session.fields.where((f) => f.isUpload).firstOrNull;
      if (uploadField != null) {
        final cleanB64 =
            imageBase64.replaceFirst(RegExp(r'^data:[^;]+;base64,'), '');
        final bytes = base64Decode(cleanB64);
        final fileName = optionalStringField(body, 'imageName') ?? 'photo.jpg';
        await _gateway.uploadAttachment(
          session,
          uploadField,
          bytes: bytes,
          fileName: fileName,
        );
        uploadedCount = 1;
      }
    }

    final values = <String, dynamic>{};
    if (body['values'] is Map) {
      values.addAll((body['values'] as Map).cast<String, dynamic>());
    } else {
      for (final field in session.fields) {
        if (field.hidden || field.readonly) continue;
        if (field.isUpload) {
          values[field.name] = uploadedCount;
        } else if (field.name == 'sjhm' ||
            field.label.contains('手机') ||
            field.label.contains('电话')) {
          if (phone.isNotEmpty) values[field.name] = phone;
        } else if (field.name == 'xxwzhfjy' ||
            field.label.contains('详细位置') ||
            field.label.contains('房间号')) {
          values[field.name] = location.isNotEmpty ? location : description;
        } else if (field.name == 'wtmsh' ||
            field.name == 'bchshm' ||
            field.label.contains('问题描述') ||
            field.label.contains('补充说明')) {
          values[field.name] = description;
        } else if (field.name == 'title' || field.label.contains('标题')) {
          values[field.name] = title;
        }
      }
    }

    final instanceId = await _gateway.submit(session, values);
    return jsonOkResponse(<String, Object?>{
      'success': true,
      'instanceId': instanceId,
      'message': '报修工单已提交',
    });
  }

  static Map<String, Object?> _formatOrderSummary(RepairOrder o) =>
      <String, Object?>{
        'id': o.id,
        'code': o.code,
        'title': o.title,
        'catalog': o.catalog,
        'department': o.department,
        'status': o.status,
        'createdAt': o.createdAt?.toIso8601String(),
        'description': o.description,
      };

  static Map<String, Object?> _formatOrderDetail(RepairOrder o) =>
      <String, Object?>{
        ..._formatOrderSummary(o),
        'statusId': o.statusId,
        'closedAt': o.closedAt?.toIso8601String(),
        'applicant': o.applicant,
        'applicantDepartment': o.applicantDepartment,
        'phone': o.phone,
        'handler': o.handler,
        'handlerDepartment': o.handlerDepartment,
        'handleResult': o.handleResult,
        'userResponse': o.userResponse,
        'score': o.score,
        'supplement': o.supplement,
        'priority': o.priority,
        'currentNode': o.currentNode,
      };
}
