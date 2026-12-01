import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers campus card, transaction, and dormitory HTTP endpoints on [router].
///
/// Routes aligned with `chilleast-browser`:
/// - `GET /api/campus/card`
/// - `GET /api/campus/card/payment-code`
/// - `GET /api/campus/card/records`
/// - `GET /api/campus/dormitory`
void registerCampusLifeRoutes(
  Router router, {
  CampusCardGateway? campusCardGateway,
  TransactionGateway? transactionGateway,
  DormitoryGateway? dormitoryGateway,
}) {
  if (campusCardGateway != null) {
    final h = _CampusCardHandler(campusCardGateway);
    router.get('/api/campus/card', h.handleCardInfo);
    router.get('/api/campus/card/payment-code', h.handlePaymentCode);
  }
  if (transactionGateway != null) {
    final h = _TransactionHandler(transactionGateway);
    router.get('/api/campus/card/records', h.handleRecords);
  }
  if (dormitoryGateway != null) {
    final h = _DormitoryHandler(dormitoryGateway);
    router.get('/api/campus/dormitory', h.handleDormitory);
  }
}

class _CampusCardHandler {
  const _CampusCardHandler(this._gateway);

  final CampusCardGateway _gateway;

  Future<Response> handleCardInfo(Request request) async {
    final forceRefresh =
        optionalBoolQueryParam(request, 'forceRefresh', defaultValue: false);
    final info = await _gateway.fetchRechargeInfo(forceRefresh: forceRefresh);
    return jsonOkResponse(info.toJson());
  }

  Future<Response> handlePaymentCode(Request request) async {
    final forceRefresh =
        optionalBoolQueryParam(request, 'forceRefresh', defaultValue: false);
    final code = await _gateway.fetchPaymentCode(forceRefresh: forceRefresh);
    return jsonOkResponse(code.toJson());
  }
}

class _TransactionHandler {
  const _TransactionHandler(this._gateway);

  final TransactionGateway _gateway;

  Future<Response> handleRecords(Request request) async {
    final days =
        optionalIntQueryParam(request, 'days', min: 1, max: 365) ?? 7;
    final tradeType = optionalQueryParam(request, 'tradeType') ?? 'all';
    final now = DateTime.now();
    final begin = now.subtract(Duration(days: days - 1));
    final beginDate = optionalQueryParam(request, 'beginDate') ?? _fmt(begin);
    final endDate = optionalQueryParam(request, 'endDate') ?? _fmt(now);

    final records = await _gateway.queryTransactions(
      beginDate: beginDate,
      endDate: endDate,
      tradeType: tradeType,
    );
    return jsonOkResponse(records.map((r) => r.toJson()).toList());
  }

  static String _fmt(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }
}

class _DormitoryHandler {
  const _DormitoryHandler(this._gateway);

  final DormitoryGateway _gateway;

  Future<Response> handleDormitory(Request request) async {
    final forceRefresh =
        optionalBoolQueryParam(request, 'forceRefresh', defaultValue: false);
    final info = await _gateway.fetchDormitoryInfo(forceRefresh: forceRefresh);
    return jsonOkResponse(info.toJson());
  }
}
