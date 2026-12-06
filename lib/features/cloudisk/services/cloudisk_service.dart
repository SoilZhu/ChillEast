import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show CloudiskSession, CloudiskListResult;

final cloudiskServiceProvider = Provider<CloudiskService>((ref) {
  return CloudiskService(gateway: ref.watch(campusApiProvider).cloudisk);
});

/// 学习通云盘操作异常
class CloudiskException implements Exception {
  final String message;
  const CloudiskException(this.message);
  @override
  String toString() => 'CloudiskException: $message';
}

/// 会话失效（需重新登录超星）
class CloudiskAuthException extends CloudiskException {
  const CloudiskAuthException(super.message);
}

/// 学习通云盘服务（委托给 `chilleast_core` 的 [CloudiskGateway]）。
class CloudiskService {
  static const String host = 'https://pan-yz.cldisk.com';
  static const String schoolFid = '128516';
  static const String appId = '3F6410F7-344C-48C3-BC43-168936D1074B';
  static const String uploadPageUrl =
      '$host/pcuserpan/upload?bigFile=0&yunpanFidEnc=&barrierFree=false&isSuperstarfirefly=';

  final DioClient _dioClient;
  CloudiskGateway? _gatewayCache;

  CloudiskService({DioClient? dioClient, CloudiskGateway? gateway})
      : _dioClient = dioClient ?? DioClient(),
        _gatewayCache = gateway;

  CloudiskGateway get _gateway => _gatewayCache ??= CloudiskGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  static CloudiskSession parseSession(String html) {
    try {
      return CloudiskParser.parseSession(html);
    } on SessionExpiredException catch (e) {
      throw CloudiskAuthException(e.message);
    } on CampusException catch (e) {
      throw CloudiskException(e.message);
    }
  }

  void invalidateSession() {
    _gatewayCache = null;
  }

  Future<T> _wrap<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on SessionExpiredException catch (e) {
      throw CloudiskAuthException(e.message);
    } on CampusException catch (e) {
      throw CloudiskException(e.message);
    }
  }

  Future<CloudiskSession> ensureSession({bool forceRefresh = false}) =>
      _wrap(() => _gateway.ensureSession(forceRefresh: forceRefresh));

  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  }) =>
      _wrap(() => _gateway.listRes(
            parentId: parentId,
            page: page,
            size: size,
          ));

  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  }) =>
      _wrap(() => _gateway.uploadJson(
            folderId: folderId,
            filename: filename,
            bytes: bytes,
          ));

  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    required String puid,
  }) =>
      _wrap(() => _gateway.deleteRes(
            resid: resid,
            encryptedId: encryptedId,
            puid: puid,
          ));

  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    required String puid,
    required String folderId,
  }) =>
      _wrap(() => _gateway.downloadBytes(
            resid: resid,
            encryptedId: encryptedId,
            puid: puid,
            folderId: folderId,
          ));
}
