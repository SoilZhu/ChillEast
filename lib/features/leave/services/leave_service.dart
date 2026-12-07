import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/platform/local_file_image.dart';

/// Overridable hook for XGXT CAS re-login, wired at app startup so
/// `features/leave` never imports `features/xgxt`.
final leaveXgxtReloginProvider =
    Provider<Future<void> Function()?>((ref) => null);

final leaveServiceProvider = Provider((ref) => LeaveService(
      gateway: ref.watch(campusApiProvider).leave,
    ));

class LeaveException implements Exception {
  final String message;
  const LeaveException(this.message);
  @override
  String toString() => message;
}

/// 请假申请服务（委托给 `chilleast_core` 的 [LeaveGateway]）。
class LeaveService {
  final Dio? _client;
  final DioClient? _dioClient;
  final Future<void> Function()? _reauthenticate;
  final Future<void> Function()? _xgxtRelogin;
  LeaveGateway? _gatewayCache;

  LeaveService({
    Dio? dio,
    DioClient? dioClient,
    Future<void> Function()? reauthenticate,
    Future<void> Function()? xgxtRelogin,
    LeaveGateway? gateway,
  })  : _client = dio,
        _dioClient =
            (gateway != null || dio != null) ? null : (dioClient ?? DioClient()),
        _reauthenticate = reauthenticate,
        _xgxtRelogin = xgxtRelogin,
        _gatewayCache = gateway;

  LeaveGateway get _gateway => _gatewayCache ??= LeaveGatewayImpl(
        dio: _client ?? _dioClient!.dio,
        reauthenticate: _reauthenticate,
        xgxtRelogin: _xgxtRelogin,
      );

  Future<T> _wrap<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on CampusException catch (e) {
      throw LeaveException(e.message);
    }
  }

  Future<List<LeaveDictItem>> fetchTypes() =>
      _wrap(() => _gateway.fetchTypes());

  Future<List<RegionNode>> fetchRegions() =>
      _wrap(() => _gateway.fetchRegions());

  Future<LeaveDuration> calculate(String start, String end) =>
      _wrap(() => _gateway.calculate(start, end));

  Future<List<LeaveRecord>> fetchList() => _wrap(() => _gateway.fetchList());

  Future<LeaveDetail> fetchRecord(String id) =>
      _wrap(() => _gateway.fetchRecord(id));

  Future<void> submit({
    required Map<String, String> fields,
    String? attachmentPath,
  }) async {
    List<int>? bytes;
    String? fileName;
    if (attachmentPath != null && attachmentPath.isNotEmpty) {
      bytes = await readLocalFileBytes(attachmentPath);
      fileName = p.basename(attachmentPath);
    }
    return _wrap(() => _gateway.submit(
          fields: fields,
          attachmentBytes: bytes,
          attachmentFilename: fileName,
        ));
  }

  Future<void> delete(String id) => _wrap(() => _gateway.delete(id));
}
