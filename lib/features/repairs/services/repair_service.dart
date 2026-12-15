import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/state/auth_state.dart';
import 'repair_area_query.dart';

final repairServiceProvider = Provider<RepairService>((ref) => RepairService(
      const AuthState.initial(),
      gateway: ref.watch(campusApiProvider).repair,
    ));

class RepairException implements Exception {
  final String message;
  final int? code;
  const RepairException(this.message, {this.code});

  bool get isUnauthorized =>
      code == 401 ||
      code == 403 ||
      message.contains('未登录') ||
      message.contains('not login') ||
      message.contains('未授权') ||
      message.contains('凭证交换失败') ||
      message.contains('会话已过期') ||
      message.contains('会话已失效');

  @override
  String toString() => message;
}

/// 报修服务（委托给 `chilleast_core` 的 [RepairGatewayImpl]）。
class RepairService {
  static const baseUrl = RepairGatewayImpl.defaultBaseUrl;
  static const catalogs = RepairCatalogs.catalogs;

  final AuthState Function()? _authGetter;
  final AuthState _fallbackAuth;
  final Dio? _dioOverride;
  final DioClient? _dioClient;
  final AppCookieManager _cookieManager;
  final Future<void> Function()? _reauthenticate;
  RepairGateway? _gatewayCache;

  RepairService(
    this._fallbackAuth, {
    AuthState Function()? authGetter,
    Dio? dio,
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    Future<void> Function()? reauthenticate,
    RepairGateway? gateway,
  })  : _authGetter = authGetter,
        _dioOverride = dio,
        _dioClient =
            (gateway != null || dio != null) ? null : (dioClient ?? DioClient()),
        _cookieManager = cookieManager ?? AppCookieManager(),
        _reauthenticate = reauthenticate,
        _gatewayCache = gateway;

  AuthState get auth => _authGetter?.call() ?? _fallbackAuth;

  String? get bxptUserId => _gateway.bxptUserId;

  static RepairCatalog resolveCatalog(RepairOrder order) =>
      RepairCatalogs.resolveCatalog(order);

  static int? parseDateToTimestamp(dynamic val) =>
      RepairParser.parseDateToTimestamp(val);

  void invalidateSession() => _gateway.invalidateSession();

  RepairGateway get _gateway => _gatewayCache ??= RepairGatewayImpl(
        dio: _dioOverride ?? _dioClient!.dio,
        getUid: () => auth.uid,
        getRealName: () => auth.realName,
        getUsername: () => auth.username,
        reauthenticate: _reauthenticate,
        clearDomainCookies: () => _cookieManager.clearDomainCookies(baseUrl),
      );

  Future<T> _wrap<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on CampusException catch (e) {
      throw RepairException(e.message, code: int.tryParse(e.code ?? ''));
    }
  }

  Future<Uint8List?> fetchAuthenticatedImageBytes(String url) =>
      _wrap(() => _gateway.fetchAuthenticatedImageBytes(url));

  Future<List<RepairOrder>> fetchOrders({
    required bool ongoing,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  }) =>
      _wrap(() => _gateway.fetchOrders(
            ongoing: ongoing,
            isDraft: isDraft,
            pageIndex: pageIndex,
            pageSize: pageSize,
          ));

  Future<RepairFormSession> loadForm(RepairCatalog catalog) =>
      _wrap(() => _gateway.loadForm(catalog));

  Future<RepairFormSession> loadDraftForm(RepairOrder order) =>
      _wrap(() => _gateway.loadDraftForm(order));

  Future<List<RepairChoice>> references(
    String type, {
    String query = '',
    String? areaCode,
    String? areaLabel,
  }) {
    final gateway = _gateway;
    if (areaCode == null ||
        areaCode.trim().isEmpty ||
        gateway is! RepairGatewayImpl) {
      return _wrap(() => gateway.references(type, query: query));
    }
    return _wrap(() async {
      final params = RepairAreaQuery.referenceParams(
        query: query,
        areaCode: areaCode,
      );
      dynamic result;
      try {
        result = await gateway.rpc('/v2/cmdb/ci/page', [type, params]);
      } catch (_) {
        // 与核心 gateway 保持一致：ci/page 不可用时回退 ci/list。
        result = await gateway.rpc('/v2/cmdb/ci/list', [type, params]);
      }
      return RepairAreaQuery.parseReferenceChoices(
        result,
        areaCode: areaCode,
        areaLabel: areaLabel,
      );
    });
  }

  Future<List<RepairChoice>> lookup(
    String lookupType, {
    List<String>? notInNames,
    String? areaCode,
    String? areaLabel,
  }) {
    final gateway = _gateway;
    if (areaCode == null ||
        areaCode.trim().isEmpty ||
        gateway is! RepairGatewayImpl) {
      return _wrap(() => gateway.lookup(
            lookupType,
            notInNames: notInNames,
          ));
    }
    return _wrap(() async {
      final params = RepairAreaQuery.lookupParams(
        lookupType: lookupType,
        notInNames: notInNames,
        areaCode: areaCode,
      );
      final result =
          await gateway.rpc('/v2/cmdb/meta/lookup/page', [params]);
      return RepairAreaQuery.parseLookupChoices(
        result,
        areaCode: areaCode,
        areaLabel: areaLabel,
      );
    });
  }

  Future<String> submit(
    RepairFormSession session,
    Map<String, dynamic> values, {
    bool isDraft = false,
  }) =>
      _wrap(() => _gateway.submit(session, values, isDraft: isDraft));

  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field, {
    required List<int> bytes,
    required String fileName,
  }) async {
    return _wrap(() => _gateway.uploadAttachment(
          session,
          field,
          bytes: bytes,
          fileName: fileName,
        ));
  }

  Future<void> deleteAttachment(String fileId) =>
      _wrap(() => _gateway.deleteAttachment(fileId));

  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  ) =>
      _wrap(() => _gateway.fetchDraftAttachments(instanceId, fieldName));

  Future<RepairOrder> fetchOrderDetail(RepairOrder order) =>
      _wrap(() => _gateway.fetchOrderDetail(order));

  Future<RepairOrder> fetchOrderDetailById(String orderId) =>
      _wrap(() => _gateway.fetchOrderDetailById(orderId));

  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    Map<String, dynamic> extraValues = const {},
  }) =>
      _wrap(() => _gateway.executeAction(
            order,
            action,
            extraValues: extraValues,
          ));

  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action}) =>
      _wrap(() => _gateway.cancelOrder(order, action: action));
}
