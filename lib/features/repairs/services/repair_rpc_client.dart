import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';

import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';

/// Thin delegate to `chilleast_core`'s [RepairGatewayImpl] for repair RPC calls.
class RepairRpcClient {
  static const baseUrl = RepairGatewayImpl.defaultBaseUrl;

  final Dio? _client;
  final DioClient? _dioClient;
  final AppCookieManager? _cookieManager;
  final Future<void> Function()? _reauthenticate;
  RepairGatewayImpl? _gateway;

  RepairRpcClient({
    Dio? dio,
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    Future<void> Function()? reauthenticate,
  })  : _client = dio,
        _dioClient = dioClient,
        _cookieManager = cookieManager,
        _reauthenticate = reauthenticate;

  Dio get dio => _client ?? (_dioClient ?? DioClient()).dio;
  AppCookieManager get _cookies => _cookieManager ?? AppCookieManager();

  RepairGatewayImpl get _repairGateway => _gateway ??= RepairGatewayImpl(
        dio: dio,
        reauthenticate: _reauthenticate,
        clearDomainCookies: () =>
            _cookies.dioCookieJar.delete(Uri.parse(baseUrl), true),
      );

  String? get bxptUserId => _repairGateway.bxptUserId;

  static String computeStamp(dynamic payload, int timestamp) =>
      RepairGatewayImpl.computeStamp(payload, timestamp);

  void invalidateSession() => _repairGateway.invalidateSession();

  Future<void> ensureSession({bool force = false}) =>
      _repairGateway.ensureSession(force: force);

  Future<dynamic> rpc(String path, dynamic params) =>
      _repairGateway.rpc(path, params);

  Future<dynamic> rpcRaw(
    String path,
    dynamic params, {
    bool batch = false,
  }) =>
      _repairGateway.rpcRaw(path, params, batch: batch);

  Future<RepairAttachment> uploadAttachmentRaw({
    required RepairFormSession session,
    required RepairField field,
    required File file,
  }) async {
    final fileName = file.path.split(Platform.pathSeparator).last;
    final bytes = await file.readAsBytes();
    return _repairGateway.uploadAttachment(
      session,
      field,
      bytes: bytes,
      fileName: fileName,
    );
  }
}
